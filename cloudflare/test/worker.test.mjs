/**
 * Worker 端到端测试（零依赖）：
 *   cd cloudflare && node --test test/
 *
 * 思路：用 Node 22 内置的 node:sqlite 内存数据库模拟 Cloudflare D1，
 * 直接执行真实的 schema.sql 与 Worker fetch 处理器，验证鉴权、同步、数据隔离等逻辑。
 */
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import worker from '../src/index.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
const SCHEMA = readFileSync(join(__dirname, '..', 'schema.sql'), 'utf8');
const SECRET = 'test-secret-for-unit-tests-0123456789';
const BASE = 'https://cabbbage-sync.test';

class FakeStatement {
  constructor(db, sql, params = []) {
    this.db = db;
    this.sql = sql;
    this.params = params;
  }

  bind(...params) {
    return new FakeStatement(this.db, this.sql, params);
  }

  async first() {
    const row = this.db.prepare(this.sql).get(...this.params);
    return row ? { ...row } : null;
  }

  async run() {
    const info = this.db.prepare(this.sql).run(...this.params);
    return { success: true, results: [], meta: { changes: Number(info.changes), last_row_id: Number(info.lastInsertRowid) } };
  }

  async all() {
    const rows = this.db.prepare(this.sql).all(...this.params).map((r) => ({ ...r }));
    return { success: true, results: rows, meta: { changes: 0 } };
  }
}

class FakeD1 {
  constructor() {
    this.db = new DatabaseSync(':memory:');
    this.db.exec(SCHEMA);
  }

  prepare(sql) {
    return new FakeStatement(this.db, sql);
  }

  async batch(statements) {
    const out = [];
    this.db.exec('BEGIN');
    try {
      for (const stmt of statements) out.push(await stmt.run());
      this.db.exec('COMMIT');
    } catch (err) {
      this.db.exec('ROLLBACK');
      throw err;
    }
    return out;
  }
}

/** 内存版 R2 Bucket（模拟 put / get / head / delete） */
class FakeBucket {
  constructor() {
    this.store = new Map();
  }

  async put(key, value, options = {}) {
    const bytes = value instanceof Uint8Array ? value : new Uint8Array(value);
    this.store.set(key, {
      bytes: Buffer.from(bytes),
      contentType: (options.httpMetadata && options.httpMetadata.contentType) || 'application/octet-stream',
      uploaded: new Date(),
    });
    return { key, size: bytes.byteLength };
  }

  async list(options = {}) {
    const prefix = options.prefix || '';
    const limit = options.limit || 1000;
    const keys = [...this.store.keys()].filter((k) => k.startsWith(prefix)).sort();
    const start = options.cursor ? Number(options.cursor) || 0 : 0;
    const slice = keys.slice(start, start + limit);
    const truncated = start + slice.length < keys.length;
    return {
      objects: slice.map((key) => {
        const item = this.store.get(key);
        return { key, size: item.bytes.length, uploaded: item.uploaded };
      }),
      truncated,
      cursor: truncated ? String(start + slice.length) : undefined,
    };
  }

  async get(key) {
    const item = this.store.get(key);
    if (!item) return null;
    return { body: item.bytes, size: item.bytes.byteLength, httpMetadata: { contentType: item.contentType } };
  }

  async head(key) {
    const item = this.store.get(key);
    if (!item) return null;
    return { size: item.bytes.byteLength, httpMetadata: { contentType: item.contentType } };
  }

  async delete(key) {
    this.store.delete(key);
  }
}

function makeEnv() {
  return { DB: new FakeD1(), BUCKET: new FakeBucket(), AUTH_SECRET: SECRET };
}

async function rawApi(env, method, path, { token, body, contentType } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (contentType) headers['Content-Type'] = contentType;
  const request = new Request(`${BASE}${path}`, { method, headers, body });
  const response = await worker.fetch(request, env);
  const buffer = Buffer.from(await response.arrayBuffer());
  return { status: response.status, headers: response.headers, buffer };
}

async function api(env, method, path, { token, body } = {}) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const request = new Request(`${BASE}${path}`, {
    method,
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const response = await worker.fetch(request, env);
  const text = await response.text();
  return { status: response.status, headers: response.headers, json: text ? JSON.parse(text) : null };
}

async function register(env, email, password = 'secret123') {
  const res = await api(env, 'POST', '/api/auth/register', { body: { email, password } });
  assert.equal(res.status, 201);
  return res.json;
}

test('健康检查与 CORS 预检', async () => {
  const env = makeEnv();
  const health = await api(env, 'GET', '/api/health');
  assert.equal(health.status, 200);
  assert.equal(health.json.ok, true);
  assert.equal(health.headers.get('access-control-allow-origin'), '*');

  const preflight = await worker.fetch(new Request(`${BASE}/api/sync`, { method: 'OPTIONS' }), env);
  assert.equal(preflight.status, 204);
  assert.match(preflight.headers.get('access-control-allow-methods'), /POST/);
});

test('注册 / 登录 / 当前用户 / 登出', async () => {
  const env = makeEnv();

  // 参数校验
  assert.equal((await api(env, 'POST', '/api/auth/register', { body: { email: 'bad', password: 'secret123' } })).status, 400);
  assert.equal((await api(env, 'POST', '/api/auth/register', { body: { email: 'a@b.com', password: '123' } })).status, 400);

  // 注册成功（邮箱统一小写）
  const reg = await api(env, 'POST', '/api/auth/register', { body: { email: '  Alice@Example.com ', password: 'secret123' } });
  assert.equal(reg.status, 201);
  assert.equal(reg.json.user.email, 'alice@example.com');
  assert.ok(reg.json.token);
  assert.equal(reg.json.user.password_hash, undefined);
  // 数据库里不能存明文密码
  const dbRow = env.DB.db.prepare('SELECT * FROM users WHERE email = ?').get('alice@example.com');
  assert.notEqual(dbRow.password_hash, 'secret123');
  assert.equal(dbRow.password_hash.length, 64);
  assert.equal(dbRow.password_salt.length, 32);

  // 重复注册
  const dup = await api(env, 'POST', '/api/auth/register', { body: { email: 'alice@example.com', password: 'secret123' } });
  assert.equal(dup.status, 409);
  assert.equal(dup.json.error.code, 'EMAIL_EXISTS');

  // 登录：错误密码 / 不存在邮箱 → 同一提示
  const badPwd = await api(env, 'POST', '/api/auth/login', { body: { email: 'alice@example.com', password: 'wrongpass' } });
  const noUser = await api(env, 'POST', '/api/auth/login', { body: { email: 'nobody@example.com', password: 'secret123' } });
  assert.equal(badPwd.status, 401);
  assert.equal(noUser.status, 401);
  assert.equal(badPwd.json.error.message, noUser.json.error.message);

  const login = await api(env, 'POST', '/api/auth/login', { body: { email: 'alice@example.com', password: 'secret123' } });
  assert.equal(login.status, 200);
  const token = login.json.token;

  // 需要登录的接口
  assert.equal((await api(env, 'GET', '/api/me')).status, 401);
  assert.equal((await api(env, 'POST', '/api/sync', { body: { since: 0, changes: [] } })).status, 401);
  const me = await api(env, 'GET', '/api/me', { token });
  assert.equal(me.status, 200);
  assert.equal(me.json.user.id, reg.json.user.id);

  // 篡改 token 负载后应失效
  const parts = token.split('.');
  const forgedPayload = Buffer.from(JSON.stringify({ sub: reg.json.user.id, tv: 0, iat: 0, exp: 9999999999 })).toString('base64url');
  const forged = await api(env, 'GET', '/api/me', { token: `${parts[0]}.${forgedPayload}.${parts[2]}` });
  assert.equal(forged.status, 401);

  // 普通登出：无状态，仅返回 ok（token 仍有效直到过期，由客户端丢弃）
  const logout = await api(env, 'POST', '/api/auth/logout', { token });
  assert.equal(logout.status, 200);
  assert.equal((await api(env, 'GET', '/api/me', { token })).status, 200);

  // 退出全部设备：旧 token 立即失效
  const logoutAll = await api(env, 'POST', '/api/auth/logout', { token, body: { all: true } });
  assert.equal(logoutAll.status, 200);
  const revoked = await api(env, 'GET', '/api/me', { token });
  assert.equal(revoked.status, 401);
  assert.equal(revoked.json.error.code, 'TOKEN_REVOKED');

  // 重新登录拿到新 token 可继续使用
  const login2 = await api(env, 'POST', '/api/auth/login', { body: { email: 'alice@example.com', password: 'secret123' } });
  assert.equal(login2.status, 200);
  assert.equal((await api(env, 'GET', '/api/me', { token: login2.json.token })).status, 200);
});

test('多用户数据严格隔离：不能读、改、删别人的数据', async () => {
  const env = makeEnv();
  const alice = await register(env, 'alice@example.com');
  const bob = await register(env, 'bob@example.com');

  // Alice 写入两条记录
  const push = await api(env, 'POST', '/api/sync', {
    token: alice.token,
    body: {
      since: 0,
      changes: [
        { collection: 'notes', id: 'n1', data: { text: 'Alice 的笔记' }, updatedAt: 1000 },
        { collection: 'notes', id: 'n2', data: { text: 'Alice 的第二条' }, updatedAt: 1000 },
      ],
    },
  });
  assert.equal(push.status, 200);
  assert.equal(push.json.conflicts.length, 0);

  // Bob 拉取：看不到任何 Alice 的数据
  const bobSync = await api(env, 'POST', '/api/sync', { token: bob.token, body: { since: 0, changes: [] } });
  assert.equal(bobSync.json.changes.length, 0);
  assert.equal(bobSync.json.cursor, 0);

  const bobList = await api(env, 'GET', '/api/records?collection=notes', { token: bob.token });
  assert.equal(bobList.json.records.length, 0);

  // Bob 直接访问同 collection + id：404
  assert.equal((await api(env, 'GET', '/api/records/notes/n1', { token: bob.token })).status, 404);

  // Bob 用相同 id 写入自己的版本：不会影响 Alice
  const bobPut = await api(env, 'PUT', '/api/records/notes/n1', {
    token: bob.token,
    body: { data: { text: 'Bob 用自己的 n1' }, updatedAt: 9999999999999 },
  });
  assert.equal(bobPut.status, 200);
  assert.equal(bobPut.json.applied, true);
  assert.equal(bobPut.json.record.data.text, 'Bob 用自己的 n1');

  // Bob 删除 n1：只删除自己的
  const bobDel = await api(env, 'DELETE', '/api/records/notes/n1?updatedAt=9999999999999', { token: bob.token });
  assert.equal(bobDel.status, 200);
  assert.equal(bobDel.json.record.deleted, true);

  // Alice 的数据原封不动
  const aliceGet = await api(env, 'GET', '/api/records/notes/n1', { token: alice.token });
  assert.equal(aliceGet.status, 200);
  assert.equal(aliceGet.json.record.data.text, 'Alice 的笔记');
  assert.equal(aliceGet.json.record.deleted, false);
  const aliceList = await api(env, 'GET', '/api/records?collection=notes', { token: alice.token });
  assert.equal(aliceList.json.records.length, 2);

  // 请求体里伪造 user_id 没有任何作用（接口不读取该字段）
  const forged = await api(env, 'POST', '/api/sync', {
    token: bob.token,
    body: { since: 0, userId: alice.user.id, user_id: alice.user.id, changes: [{ collection: 'notes', id: 'x1', data: { text: 'x' }, updatedAt: 1, user_id: alice.user.id }] },
  });
  assert.equal(forged.status, 200);
  const aliceList2 = await api(env, 'GET', '/api/records?collection=notes', { token: alice.token });
  assert.equal(aliceList2.json.records.length, 2);
  const bobList2 = await api(env, 'GET', '/api/records?collection=notes', { token: bob.token });
  assert.equal(bobList2.json.records.length, 1);

  // Alice 的「退出全部设备」不影响 Bob
  await api(env, 'POST', '/api/auth/logout', { token: alice.token, body: { all: true } });
  assert.equal((await api(env, 'GET', '/api/me', { token: bob.token })).status, 200);
});

test('增量同步：推送、拉取、LWW 冲突、软删除', async () => {
  const env = makeEnv();
  const user = await register(env, 'sync@example.com');
  const token = user.token;

  // 设备 A：推送两条
  const push1 = await api(env, 'POST', '/api/sync', {
    token,
    body: {
      since: 0,
      changes: [
        { collection: 'notes', id: 'n1', data: { text: 'v1', cabId: 250 }, updatedAt: 1000 },
        { collection: 'marathons', id: 'm1', data: { name: '上马' }, updatedAt: 1000 },
      ],
    },
  });
  assert.equal(push1.status, 200);
  assert.equal(push1.json.conflicts.length, 0);
  assert.equal(push1.json.changes.length, 2, '自己推送的记录会作为回声返回');
  const cursor1 = push1.json.cursor;
  assert.equal(cursor1, 2);

  // 再拉一次（since = cursor1）无新变更
  const empty = await api(env, 'POST', '/api/sync', { token, body: { since: cursor1, changes: [] } });
  assert.equal(empty.json.changes.length, 0);
  assert.equal(empty.json.cursor, cursor1);

  // 设备 B：从 0 全量拉取，拿到 2 条
  const deviceB = await api(env, 'POST', '/api/sync', { token, body: { since: 0, changes: [] } });
  assert.equal(deviceB.json.changes.length, 2);
  assert.equal(deviceB.json.cursor, 2);

  // 设备 B：更新 n1（updatedAt = 2000）
  const update = await api(env, 'POST', '/api/sync', {
    token,
    body: { since: 2, changes: [{ collection: 'notes', id: 'n1', data: { text: 'v2', cabId: 250 }, updatedAt: 2000 }] },
  });
  assert.equal(update.json.conflicts.length, 0);
  assert.equal(update.json.cursor, 3);

  // 设备 A：用更旧的时间戳（1500）覆盖 → 被拒绝，返回服务端当前版本
  const stale = await api(env, 'POST', '/api/sync', {
    token,
    body: { since: cursor1, changes: [{ collection: 'notes', id: 'n1', data: { text: 'stale' }, updatedAt: 1500 }] },
  });
  assert.equal(stale.json.conflicts.length, 1);
  assert.equal(stale.json.conflicts[0].data.text, 'v2');
  assert.equal(stale.json.conflicts[0].updatedAt, 2000);
  // 同时拉到了设备 B 的更新
  const pulledN1 = stale.json.changes.find((c) => c.collection === 'notes' && c.id === 'n1');
  assert.equal(pulledN1.data.text, 'v2');

  // 服务端数据保持 v2
  const check = await api(env, 'GET', '/api/records/notes/n1', { token });
  assert.equal(check.json.record.data.text, 'v2');

  // 删除（updatedAt = 3000）→ 生成墓碑，其他设备可拉到
  const del = await api(env, 'POST', '/api/sync', {
    token,
    body: { since: 2, changes: [{ collection: 'notes', id: 'n1', data: {}, updatedAt: 3000, deleted: true }] },
  });
  assert.equal(del.json.conflicts.length, 0);
  const tombstone = del.json.changes.find((c) => c.collection === 'notes' && c.id === 'n1');
  assert.equal(tombstone.deleted, true);

  // 用更旧的删除时间戳再删 → 冲突
  const staleDel = await api(env, 'POST', '/api/sync', {
    token,
    body: { since: del.json.cursor, changes: [{ collection: 'notes', id: 'n1', data: {}, updatedAt: 2500, deleted: true }] },
  });
  assert.equal(staleDel.json.conflicts.length, 1);
  assert.equal(staleDel.json.conflicts[0].deleted, true);

  // 默认列表不返回墓碑，includeDeleted=1 才返回
  const list = await api(env, 'GET', '/api/records?collection=notes', { token });
  assert.equal(list.json.records.length, 0);
  const listAll = await api(env, 'GET', '/api/records?collection=notes&includeDeleted=1', { token });
  assert.equal(listAll.json.records.length, 1);
  assert.equal(listAll.json.records[0].deleted, true);

  // 删除后的记录可以重新创建（updatedAt 更新）
  const recreate = await api(env, 'POST', '/api/sync', {
    token,
    body: { since: del.json.cursor, changes: [{ collection: 'notes', id: 'n1', data: { text: '复活' }, updatedAt: 4000 }] },
  });
  assert.equal(recreate.json.conflicts.length, 0);
  assert.equal((await api(env, 'GET', '/api/records/notes/n1', { token })).json.record.data.text, '复活');
});

test('单条 CRUD 接口与参数校验', async () => {
  const env = makeEnv();
  const { token } = await register(env, 'crud@example.com');

  // PUT 新增
  const put = await api(env, 'PUT', '/api/records/health_weights/2026-12-23', {
    token,
    body: { data: { date: '2026-12-23', value: 130.5 }, updatedAt: 5000 },
  });
  assert.equal(put.status, 200);
  assert.equal(put.json.applied, true);
  assert.equal(put.json.record.data.value, 130.5);

  // PUT 更旧版本 → applied=false 并返回服务端版本
  const stale = await api(env, 'PUT', '/api/records/health_weights/2026-12-23', {
    token,
    body: { data: { date: '2026-12-23', value: 99 }, updatedAt: 4000 },
  });
  assert.equal(stale.json.applied, false);
  assert.equal(stale.json.record.data.value, 130.5);

  // GET 单条
  const one = await api(env, 'GET', '/api/records/health_weights/2026-12-23', { token });
  assert.equal(one.status, 200);
  assert.equal(one.json.record.data.value, 130.5);

  // GET 列表按集合过滤
  await api(env, 'PUT', '/api/records/quotes/q1', { token, body: { data: { text: '慢慢来，比较快' }, updatedAt: 6000 } });
  const list = await api(env, 'GET', '/api/records?collection=quotes', { token });
  assert.equal(list.json.records.length, 1);
  assert.equal(list.json.records[0].id, 'q1');
  const all = await api(env, 'GET', '/api/records', { token });
  assert.equal(all.json.records.length, 2);

  // DELETE 软删除
  const del = await api(env, 'DELETE', '/api/records/quotes/q1?updatedAt=7000', { token });
  assert.equal(del.json.applied, true);
  assert.equal(del.json.record.deleted, true);
  assert.equal((await api(env, 'GET', '/api/records?collection=quotes', { token })).json.records.length, 0);

  // 参数校验
  assert.equal((await api(env, 'PUT', '/api/records/Bad-Collection/x1', { token, body: { data: {}, updatedAt: 1 } })).status, 400);
  assert.equal((await api(env, 'PUT', '/api/records/notes/bad id!', { token, body: { data: {}, updatedAt: 1 } })).status, 400);
  assert.equal((await api(env, 'PUT', '/api/records/notes/n1', { token, body: { data: [1, 2], updatedAt: 1 } })).status, 400);
  assert.equal((await api(env, 'PUT', '/api/records/notes/n1', { token, body: { updatedAt: 1 } })).status, 400);
  assert.equal((await api(env, 'GET', '/api/nope', { token })).status, 404);
  assert.equal((await api(env, 'DELETE', '/api/sync', { token })).status, 405);

  // 单批最多 20 条
  const tooMany = Array.from({ length: 21 }, (_, i) => ({ collection: 'notes', id: `x${i}`, data: {}, updatedAt: 1 }));
  const batchErr = await api(env, 'POST', '/api/sync', { token, body: { since: 0, changes: tooMany } });
  assert.equal(batchErr.status, 400);
  assert.equal(batchErr.json.error.code, 'BATCH_TOO_LARGE');

  // 非法 JSON
  const badJson = await worker.fetch(
    new Request(`${BASE}/api/sync`, { method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: '{oops' }),
    env,
  );
  assert.equal(badJson.status, 400);

  // changes 不是数组
  assert.equal((await api(env, 'POST', '/api/sync', { token, body: { since: 0, changes: 'x' } })).status, 400);

  // 未配置 AUTH_SECRET 时 fail closed
  const noSecret = { DB: env.DB, AUTH_SECRET: '' };
  const misconfigured = await api(noSecret, 'POST', '/api/auth/login', { body: { email: 'crud@example.com', password: 'secret123' } });
  assert.equal(misconfigured.status, 500);
  assert.equal(misconfigured.json.error.code, 'SERVER_MISCONFIGURED');
});

test('拉取分页 hasMore 与 510 条记录完整同步', async () => {
  const env = makeEnv();
  const { token } = await register(env, 'paging@example.com');
  const total = 510;
  for (let start = 0; start < total; start += 20) {
    const changes = [];
    for (let i = start; i < Math.min(start + 20, total); i++) {
      changes.push({ collection: 'notes', id: `n${i}`, data: { text: `note ${i}` }, updatedAt: 1000 + i });
    }
    const res = await api(env, 'POST', '/api/sync', { token, body: { since: 0, changes } });
    assert.equal(res.status, 200);
    assert.equal(res.json.conflicts.length, 0);
  }

  // 新设备从 0 拉取，分页循环直到 hasMore=false
  let cursor = 0;
  const received = new Map();
  let rounds = 0;
  let hasMore = true;
  while (hasMore) {
    rounds++;
    const res = await api(env, 'POST', '/api/sync', { token, body: { since: cursor, changes: [] } });
    assert.equal(res.status, 200);
    for (const c of res.json.changes) received.set(c.id, c);
    cursor = res.json.cursor;
    hasMore = res.json.hasMore;
    assert.ok(rounds < 10);
  }
  assert.equal(received.size, total);
  assert.equal(rounds, 2, '510 条记录应分 2 页拉取（每页 500）');
  for (const [id, c] of received) {
    assert.equal(c.data.text, `note ${id.slice(1)}`);
  }
});

test('R2 图片附件：上传 / 下载 / HEAD / 删除 / 用户隔离 / 校验', async () => {
  const env = makeEnv();
  const alice = await register(env, 'alice-r2@example.com');
  const bob = await register(env, 'bob-r2@example.com');
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]);

  // 未登录
  assert.equal((await rawApi(env, 'PUT', '/api/files/pic1.jpg', { body: jpeg, contentType: 'image/jpeg' })).status, 401);

  // 上传
  const up = await rawApi(env, 'PUT', '/api/files/pic1.jpg', { token: alice.token, body: jpeg, contentType: 'image/jpeg' });
  assert.equal(up.status, 200);
  const upJson = JSON.parse(up.buffer.toString());
  assert.equal(upJson.ok, true);
  assert.equal(upJson.name, 'pic1.jpg');
  assert.equal(upJson.size, jpeg.length);
  // 对象 key 带用户前缀
  assert.ok(env.BUCKET.store.has(`u/${alice.user.id}/pic1.jpg`));

  // 下载：字节与 Content-Type 一致
  const down = await rawApi(env, 'GET', '/api/files/pic1.jpg', { token: alice.token });
  assert.equal(down.status, 200);
  assert.equal(down.headers.get('content-type'), 'image/jpeg');
  assert.equal(down.headers.get('access-control-allow-origin'), '*');
  assert.deepEqual(new Uint8Array(down.buffer), jpeg);

  // HEAD：存在 / 不存在
  const head = await rawApi(env, 'HEAD', '/api/files/pic1.jpg', { token: alice.token });
  assert.equal(head.status, 200);
  assert.equal(head.headers.get('content-length'), String(jpeg.length));
  assert.equal((await rawApi(env, 'HEAD', '/api/files/nope.jpg', { token: alice.token })).status, 404);
  assert.equal((await rawApi(env, 'GET', '/api/files/nope.jpg', { token: alice.token })).status, 404);

  // 用户隔离：Bob 读不到 Alice 的文件；同名上传互不影响；Bob 删除不影响 Alice
  assert.equal((await rawApi(env, 'GET', '/api/files/pic1.jpg', { token: bob.token })).status, 404);
  assert.equal((await rawApi(env, 'HEAD', '/api/files/pic1.jpg', { token: bob.token })).status, 404);
  const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47]);
  const bobUp = await rawApi(env, 'PUT', '/api/files/pic1.jpg', { token: bob.token, body: png, contentType: 'image/png' });
  assert.equal(bobUp.status, 200);
  assert.ok(env.BUCKET.store.has(`u/${bob.user.id}/pic1.jpg`));
  const aliceDown = await rawApi(env, 'GET', '/api/files/pic1.jpg', { token: alice.token });
  assert.deepEqual(new Uint8Array(aliceDown.buffer), jpeg);
  assert.equal((await rawApi(env, 'DELETE', '/api/files/pic1.jpg', { token: bob.token })).status, 200);
  assert.equal((await rawApi(env, 'GET', '/api/files/pic1.jpg', { token: alice.token })).status, 200);

  // 参数校验
  assert.equal((await rawApi(env, 'PUT', '/api/files/a..b.jpg', { token: alice.token, body: jpeg, contentType: 'image/jpeg' })).status, 400);
  assert.equal((await rawApi(env, 'PUT', '/api/files/..%2Fsecret.jpg', { token: alice.token, body: jpeg, contentType: 'image/jpeg' })).status, 400);
  assert.equal((await rawApi(env, 'PUT', '/api/files/.hidden', { token: alice.token, body: jpeg, contentType: 'image/jpeg' })).status, 400);
  assert.equal((await rawApi(env, 'PUT', '/api/files/a/b.jpg', { token: alice.token, body: jpeg, contentType: 'image/jpeg' })).status, 400);
  assert.equal((await rawApi(env, 'PUT', `/api/files/${'a'.repeat(129)}.jpg`, { token: alice.token, body: jpeg, contentType: 'image/jpeg' })).status, 400);
  assert.equal((await rawApi(env, 'PUT', '/api/files/a.txt', { token: alice.token, body: jpeg, contentType: 'text/plain' })).status, 415);
  assert.equal((await rawApi(env, 'PUT', '/api/files/empty.jpg', { token: alice.token, body: new Uint8Array(0), contentType: 'image/jpeg' })).status, 400);

  // 超过 10MB → 413
  const tooBig = new Uint8Array(10 * 1024 * 1024 + 1);
  assert.equal((await rawApi(env, 'PUT', '/api/files/big.jpg', { token: alice.token, body: tooBig, contentType: 'image/jpeg' })).status, 413);

  // 删除
  assert.equal((await rawApi(env, 'DELETE', '/api/files/pic1.jpg', { token: alice.token })).status, 200);
  assert.equal((await rawApi(env, 'GET', '/api/files/pic1.jpg', { token: alice.token })).status, 404);

  // 未绑定 R2 → 501 R2_NOT_CONFIGURED（客户端据此降级为只同步文字）
  const noR2 = { DB: env.DB, AUTH_SECRET: SECRET };
  const noBucket = await rawApi(noR2, 'PUT', '/api/files/pic1.jpg', { token: alice.token, body: jpeg, contentType: 'image/jpeg' });
  assert.equal(noBucket.status, 501);
  assert.equal(JSON.parse(noBucket.buffer.toString()).error.code, 'R2_NOT_CONFIGURED');
});

test('R2 附件列表：仅返回自己的文件 / 分页 / 未绑定 R2 降级', async () => {
  const env = makeEnv();
  const alice = await register(env, 'alice-list@example.com');
  const bob = await register(env, 'bob-list@example.com');
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 9, 9]);
  const png = new Uint8Array([0x89, 0x50, 0x4e, 0x47, 7]);

  // 未登录
  assert.equal((await api(env, 'GET', '/api/files')).status, 401);

  // 空列表
  const empty = await api(env, 'GET', '/api/files', { token: alice.token });
  assert.equal(empty.status, 200);
  assert.deepEqual(empty.json.files, []);
  assert.equal(empty.json.hasMore, false);
  assert.equal(empty.json.nextCursor, null);

  // Alice 传 3 个、Bob 传 1 个
  for (const name of ['a.jpg', 'b.png', 'c.jpg']) {
    const r = await rawApi(env, 'PUT', `/api/files/${name}`, {
      token: alice.token,
      body: name.endsWith('.png') ? png : jpeg,
      contentType: name.endsWith('.png') ? 'image/png' : 'image/jpeg',
    });
    assert.equal(r.status, 200);
  }
  assert.equal((await rawApi(env, 'PUT', '/api/files/bob.jpg', { token: bob.token, body: jpeg, contentType: 'image/jpeg' })).status, 200);

  // 完整列表：只含自己的 3 个文件，带 size / uploaded
  const all = await api(env, 'GET', '/api/files', { token: alice.token });
  assert.equal(all.status, 200);
  assert.deepEqual(all.json.files.map((f) => f.name), ['a.jpg', 'b.png', 'c.jpg']);
  assert.equal(all.json.files.find((f) => f.name === 'b.png').size, png.length);
  assert.ok(all.json.files.every((f) => f.uploaded > 0));
  assert.equal(all.json.hasMore, false);

  // 分页：limit=2 → 第一页 2 个 + nextCursor；第二页 1 个 + 结束
  const page1 = await api(env, 'GET', '/api/files?limit=2', { token: alice.token });
  assert.deepEqual(page1.json.files.map((f) => f.name), ['a.jpg', 'b.png']);
  assert.equal(page1.json.hasMore, true);
  assert.ok(page1.json.nextCursor);
  const page2 = await api(env, 'GET', `/api/files?limit=2&cursor=${encodeURIComponent(page1.json.nextCursor)}`, { token: alice.token });
  assert.deepEqual(page2.json.files.map((f) => f.name), ['c.jpg']);
  assert.equal(page2.json.hasMore, false);
  assert.equal(page2.json.nextCursor, null);

  // Bob 只能看到自己的文件
  const bobAll = await api(env, 'GET', '/api/files', { token: bob.token });
  assert.deepEqual(bobAll.json.files.map((f) => f.name), ['bob.jpg']);

  // 未绑定 R2 → 501
  const noR2 = { DB: env.DB, AUTH_SECRET: SECRET };
  const noBucket = await api(noR2, 'GET', '/api/files', { token: alice.token });
  assert.equal(noBucket.status, 501);
  assert.equal(noBucket.json.error.code, 'R2_NOT_CONFIGURED');
});

test('密码强度、图片格式白名单与登录限流', async () => {
  const env = makeEnv();

  // 注册密码至少 8 位
  const weak = await api(env, 'POST', '/api/auth/register', {
    body: { email: 'weak@example.com', password: '1234567' },
  });
  assert.equal(weak.status, 400);
  assert.equal(weak.json.error.code, 'INVALID_PASSWORD');
  const ok = await register(env, 'strong@example.com', '12345678');
  assert.ok(ok.token);

  // 图片附件只允许常见位图格式（SVG 等带脚本风险的格式被拒）
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0]);
  const svg = await rawApi(env, 'PUT', '/api/files/a.svg', {
    token: ok.token,
    body: jpeg,
    contentType: 'image/svg+xml',
  });
  assert.equal(svg.status, 415);

  // 同一 IP + 邮箱连续失败 10 次后返回 429
  for (let i = 0; i < 10; i++) {
    const bad = await api(env, 'POST', '/api/auth/login', {
      body: { email: 'strong@example.com', password: 'wrong-password' },
    });
    assert.equal(bad.status, 401);
  }
  const blocked = await api(env, 'POST', '/api/auth/login', {
    body: { email: 'strong@example.com', password: '12345678' },
  });
  assert.equal(blocked.status, 429);
  assert.equal(blocked.json.error.code, 'TOO_MANY_REQUESTS');
});

test('注销账号：密码校验、清空云端记录与 R2 附件、token 失效', async () => {
  const env = makeEnv();
  const user = await register(env, 'delete-me@example.com', 'password123');
  const jpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 9, 8, 7]);

  const put = await api(env, 'POST', '/api/sync', {
    token: user.token,
    body: {
      since: 0,
      changes: [
        {
          collection: 'notes',
          id: 'note-1',
          data: { text: 'hello', cabId: 250 },
          updatedAt: Date.now(),
        },
      ],
    },
  });
  assert.equal(put.status, 200);
  const up = await rawApi(env, 'PUT', '/api/files/pic.jpg', {
    token: user.token,
    body: jpeg,
    contentType: 'image/jpeg',
  });
  assert.equal(up.status, 200);

  // 未登录不能注销
  assert.equal((await api(env, 'POST', '/api/account/delete', { body: { password: 'password123' } })).status, 401);
  // 密码错误 → 403，数据保留
  const wrong = await api(env, 'POST', '/api/account/delete', {
    token: user.token,
    body: { password: 'nope-nope' },
  });
  assert.equal(wrong.status, 403);
  // 正确密码 → 200
  const done = await api(env, 'POST', '/api/account/delete', {
    token: user.token,
    body: { password: 'password123' },
  });
  assert.equal(done.status, 200);
  assert.equal(done.json.ok, true);

  // 账号与记录、附件全部清空，旧 token 失效
  assert.equal((await api(env, 'GET', '/api/me', { token: user.token })).status, 401);
  assert.equal((await api(env, 'POST', '/api/auth/login', { body: { email: 'delete-me@example.com', password: 'password123' } })).status, 401);
  assert.equal(env.BUCKET.store.size, 0);
  const restarted = await register(env, 'delete-me@example.com', 'password123');
  const pull = await api(env, 'POST', '/api/sync', { token: restarted.token, body: { since: 0, changes: [] } });
  assert.equal(pull.json.changes.length, 0);
});

test('AI 日记总结：鉴权、配置校验、上游调用与错误映射', async () => {
  const env = makeEnv();
  const user = await register(env, 'ai-summary@example.com', 'password123');

  // 未登录不能调用
  assert.equal((await api(env, 'POST', '/api/ai/summary', { body: { date: '2026-12-27', content: '今天跑步 5km' } })).status, 401);

  // 服务端未配置智谱 Key → 503
  const noKey = await api(env, 'POST', '/api/ai/summary', {
    token: user.token,
    body: { date: '2026-12-27', content: '今天跑步 5km' },
  });
  assert.equal(noKey.status, 503);
  assert.equal(noKey.json.error.code, 'AI_NOT_CONFIGURED');

  // 配置 Key 后，空内容 → 400
  env.ZHIPU_API_KEY = 'test-zhipu-key';
  const empty = await api(env, 'POST', '/api/ai/summary', { token: user.token, body: { date: '2026-12-27', content: '  ' } });
  assert.equal(empty.status, 400);
  assert.equal(empty.json.error.code, 'EMPTY_CONTENT');

  // 模拟智谱接口成功返回
  const originalFetch = globalThis.fetch;
  let captured = null;
  try {
    globalThis.fetch = async (url, init) => {
      captured = { url, init, body: JSON.parse(init.body) };
      return new Response(JSON.stringify({ choices: [{ message: { content: '今天完成了 5 公里跑步，状态不错。' } }] }), {
        status: 200,
        headers: { 'Content-Type': 'application/json' },
      });
    };
    const ok = await api(env, 'POST', '/api/ai/summary', {
      token: user.token,
      body: { date: '2026-12-27', content: '08:10 日记：今天跑步 5km' },
    });
    assert.equal(ok.status, 200);
    assert.equal(ok.json.summary, '今天完成了 5 公里跑步，状态不错。');
    assert.equal(ok.json.model, 'glm-4-flash');
    assert.equal(captured.url, 'https://open.bigmodel.cn/api/paas/v4/chat/completions');
    assert.equal(captured.init.headers.Authorization, 'Bearer test-zhipu-key');
    assert.equal(captured.body.model, 'glm-4-flash');
    assert.ok(captured.body.messages[1].content.includes('今天跑步 5km'));

    // 上游 429 → 429 AI_RATE_LIMITED
    globalThis.fetch = async () => new Response(JSON.stringify({ error: { message: 'rate limited' } }), { status: 429 });
    const limited = await api(env, 'POST', '/api/ai/summary', {
      token: user.token,
      body: { date: '2026-12-27', content: '今天的记录' },
    });
    assert.equal(limited.status, 429);
    assert.equal(limited.json.error.code, 'AI_RATE_LIMITED');

    // 上游 401 → 502 AI_AUTH_FAILED
    globalThis.fetch = async () => new Response(JSON.stringify({ error: { message: 'invalid api key' } }), { status: 401 });
    const badKey = await api(env, 'POST', '/api/ai/summary', {
      token: user.token,
      body: { date: '2026-12-27', content: '今天的记录' },
    });
    assert.equal(badKey.status, 502);
    assert.equal(badKey.json.error.code, 'AI_AUTH_FAILED');
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('AI 饮食热量分析：鉴权、空内容、JSON 解析与错误映射', async () => {
  const env = makeEnv();
  const user = await register(env, 'ai-calorie@example.com', 'password123');

  // 未登录不能调用
  assert.equal((await api(env, 'POST', '/api/ai/calories', { body: { date: '2026-12-29', meals: { breakfast: '鸡蛋牛奶' } } })).status, 401);

  // 服务端未配置智谱 Key → 503
  const noKey = await api(env, 'POST', '/api/ai/calories', {
    token: user.token,
    body: { date: '2026-12-29', meals: { breakfast: '鸡蛋牛奶' } },
  });
  assert.equal(noKey.status, 503);
  assert.equal(noKey.json.error.code, 'AI_NOT_CONFIGURED');

  // 配置 Key 后，三餐都为空 → 400
  env.ZHIPU_API_KEY = 'test-zhipu-key';
  const empty = await api(env, 'POST', '/api/ai/calories', {
    token: user.token,
    body: { date: '2026-12-29', meals: { breakfast: '  ', lunch: '', dinner: '' } },
  });
  assert.equal(empty.status, 400);
  assert.equal(empty.json.error.code, 'EMPTY_CONTENT');

  const originalFetch = globalThis.fetch;
  let captured = null;
  try {
    // 模型输出带代码块包裹的 JSON，也应能解析；未填写的晚餐强制为 0
    globalThis.fetch = async (url, init) => {
      captured = { url, init, body: JSON.parse(init.body) };
      return new Response(JSON.stringify({
        choices: [{ message: { content: '```json\n{"breakfast":320,"lunch":650,"dinner":540}\n```' } }],
      }), { status: 200, headers: { 'Content-Type': 'application/json' } });
    };
    const ok = await api(env, 'POST', '/api/ai/calories', {
      token: user.token,
      body: { date: '2026-12-29', meals: { breakfast: '两个鸡蛋一杯牛奶', lunch: '牛肉面', dinner: '' } },
    });
    assert.equal(ok.status, 200);
    assert.deepEqual(ok.json.meals, { breakfast: 320, lunch: 650, dinner: 0 });
    assert.equal(ok.json.total, 970);
    assert.equal(ok.json.model, 'glm-4-flash');
    assert.equal(captured.url, 'https://open.bigmodel.cn/api/paas/v4/chat/completions');
    assert.equal(captured.init.headers.Authorization, 'Bearer test-zhipu-key');
    assert.ok(captured.body.messages[1].content.includes('牛肉面'));
    assert.ok(captured.body.messages[1].content.includes('晚餐：未填写'));

    // 无法解析的模型输出 → 502 AI_BAD_RESPONSE
    globalThis.fetch = async () => new Response(JSON.stringify({
      choices: [{ message: { content: '大概一千卡左右' } }],
    }), { status: 200 });
    const bad = await api(env, 'POST', '/api/ai/calories', {
      token: user.token,
      body: { date: '2026-12-29', meals: { breakfast: '两个鸡蛋' } },
    });
    assert.equal(bad.status, 502);
    assert.equal(bad.json.error.code, 'AI_BAD_RESPONSE');
  } finally {
    globalThis.fetch = originalFetch;
  }
});
