/**
 * Cabbbage 云同步 Worker（Cloudflare Workers + D1，零第三方依赖，免费套餐可用）
 *
 * 提供的接口（全部返回 JSON）：
 *   GET    /api/health                         健康检查（无需登录）
 *   POST   /api/auth/register                  注册：{ email, password } → { token, expiresAt, user }
 *   POST   /api/auth/login                     登录：{ email, password } → { token, expiresAt, user }
 *   POST   /api/auth/logout                    登出：默认仅返回 ok（客户端丢弃 token 即可）；
 *                                              传入 { all: true } 会递增 token_version，使该账号所有已签发 token 立即失效
 *   GET    /api/me                             当前登录用户信息
 *   POST   /api/sync                           增量同步：{ since, changes: [...] } → { cursor, hasMore, changes, conflicts }
 *   GET    /api/records?collection=&since=&limit=&includeDeleted=
 *                                              查询当前用户的记录列表（可按集合 / 变更序号过滤）
 *   GET    /api/records/:collection/:id        查询单条记录
 *   PUT    /api/records/:collection/:id        新增或修改单条记录：{ data, updatedAt? }
 *   DELETE /api/records/:collection/:id?updatedAt=  软删除单条记录
 *   GET    /api/files                          列出当前账号的图片附件（name / size / uploaded）
 *   PUT    /api/files/:name                    上传图片附件（原始二进制 body，Content-Type: image/*）→ { ok, name, size, contentType }
 *   GET    /api/files/:name                    下载图片附件（必须登录，且只能访问自己上传的文件）
 *   HEAD   /api/files/:name                    检查图片是否存在（返回 Content-Length / Content-Type）
 *   DELETE /api/files/:name                    删除图片附件
 *   POST   /api/ai/summary                     AI 日记总结：{ date, content } → { summary, model }
 *   POST   /api/ai/calories                    AI 饮食热量分析：{ date, meals: { breakfast, lunch, dinner } }
 *                                              → { meals: { breakfast, lunch, dinner }, total, model }
 *                                              由服务端用 ZHIPU_API_KEY 调智谱 GLM Flash（免费模型），不向客户端暴露 Key
 *
 * 文件存储（Cloudflare R2，绑定变量 BUCKET）：
 *   - 实际对象 key 固定为 `u/<token 用户 id>/<name>`，name 由客户端生成（如 1735..._1.jpg）；
 *   - 所有文件接口先经过 authenticate()，客户端只能操作自己前缀下的对象，无法跨用户读取/覆盖/删除；
 *   - 单文件上限 10MB，Content-Type 必须是 image/*；文件名只允许字母数字与 . _ -。
 *
 * 数据隔离（硬性要求）：
 *   1. 除 register / login / health 外，所有接口必须先通过 authenticate() 校验 Bearer token；
 *   2. 当前用户 id 只取自 token 校验后的数据库用户记录，绝不读取请求体 / 查询参数里的 user_id；
 *   3. 所有 records / user_seq 的 SQL 都带 `user_id = ?` 条件，且绑定值一律是 token 用户 id；
 *   4. records 主键为 (user_id, collection, record_id)，不同用户即使 record_id 相同也互不影响。
 *
 * 冲突策略：Last-Write-Wins —— 客户端每条记录带 updatedAt（毫秒），
 *   仅当传入 updated_at >= 库中 updated_at 时才覆盖；否则该条被视为冲突，返回服务端当前版本供客户端采纳。
 */

const PBKDF2_ITERATIONS = 100000; // Workers WebCrypto PBKDF2 迭代次数上限为 100000
const TOKEN_TTL_MS = 30 * 24 * 60 * 60 * 1000; // 登录态有效期 30 天
const MAX_BODY_BYTES = 1024 * 1024; // 单个请求体上限 1MB
const MAX_RECORDS_PER_PUSH = 20; // 单次同步最多推送 20 条（D1 免费版每次调用最多 50 条查询，留足余量）
const MAX_RECORD_BYTES = 256 * 1024; // 单条记录 data 上限 256KB
const PULL_LIMIT = 500; // 单次最多返回 500 条变更（客户端据 hasMore 继续拉取）
const MAX_FUTURE_SKEW_MS = 5 * 60 * 1000; // 允许客户端时间快于服务端 5 分钟，超出则按服务端当前时间处理
const COLLECTION_RE = /^[a-z][a-z0-9_]{0,39}$/;
const RECORD_ID_RE = /^[A-Za-z0-9_.:-]{1,128}$/;
const MAX_FILE_BYTES = 10 * 1024 * 1024; // 单个图片附件上限 10MB（需与 Flutter 端 CloudConfig.maxImageBytes 一致）
const MAX_USER_STORAGE_BYTES = 500 * 1024 * 1024; // 每个账号 R2 附件总容量上限 500MB
const MAX_LIST_FILES = 1000; // GET /api/files 单次最多返回的附件数（R2 list 上限）
const FILE_NAME_RE = /^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const MIN_PASSWORD_LEN = 8;
const MAX_PASSWORD_LEN = 72;
// 仅允许常见位图格式（不允许 image/svg+xml 等可执行脚本的格式）
const ALLOWED_IMAGE_TYPES = new Set([
  'image/jpeg',
  'image/png',
  'image/gif',
  'image/webp',
  'image/bmp',
  'image/heic',
  'image/heif',
]);
// 登录 / 注册 / 注销的频率限制（单 isolate 内存计数，按 IP(+邮箱) 滑窗）
const LOGIN_WINDOW_MS = 10 * 60 * 1000;
const LOGIN_MAX_FAILURES = 10;
const REGISTER_WINDOW_MS = 60 * 60 * 1000;
const REGISTER_MAX_PER_IP = 20;
const ACCOUNT_DELETE_WINDOW_MS = 10 * 60 * 1000;
const ACCOUNT_DELETE_MAX_FAILURES = 5;

// AI 日记总结（智谱 GLM Flash）：单用户限流 + 输入截断，避免免费额度被刷
const AI_DEFAULT_MODEL = 'glm-4-flash';
const AI_API_URL = 'https://open.bigmodel.cn/api/paas/v4/chat/completions';
const AI_MAX_INPUT_CHARS = 6000; // 单次送给模型的最大字数（个人一天的日记通常远小于此）
const AI_MAX_OUTPUT_TOKENS = 500;
const AI_UPSTREAM_TIMEOUT_MS = 20000;
const AI_WINDOW_MS = 60 * 60 * 1000; // 每小时计数窗口
const AI_MAX_PER_WINDOW = 30; // 单用户每小时最多 30 次，个人每天几次完全够用
const AI_SYSTEM_PROMPT =
  '你是一位温和、简洁的中文日记总结助手。请根据用户当天记录的日记、笔记和健康数据，' +
  '写一段 80～150 字的中文总结：概括这一天做了什么、状态如何。只依据给出的事实，' +
  '不要编造没有出现的内容，不要评判或说教，不要使用标题、列表或 Markdown 格式，直接输出总结正文。';

// AI 饮食热量分析（同样走智谱 GLM Flash；只输出严格 JSON，服务端解析后再返回客户端）
const AI_CALORIE_MAX_INPUT_CHARS = 500; // 单餐食物描述最大字数
const AI_CALORIE_SYSTEM_PROMPT =
  '你是一位严谨的中文营养热量估算助手。请根据用户提供的早、午、晚三餐食物描述，' +
  '估算每一餐的热量（单位：千卡，kcal）。只输出一个 JSON 对象，不要输出任何解释、' +
  '前后缀或 Markdown 代码块，格式固定为：{"breakfast":整数,"lunch":整数,"dinner":整数}。' +
  '某餐未填写时该餐填 0；描述不完整时按常见份量合理估算；数值四舍五入取整数。';

const RECORD_COLUMNS = 'SELECT collection, record_id, data, updated_at, deleted, seq FROM records';

// Last-Write-Wins 写入：只有传入版本不旧于库中版本时才覆盖
const UPSERT_RECORD_SQL = `
  INSERT INTO records (user_id, collection, record_id, data, updated_at, deleted, seq)
  VALUES (?, ?, ?, ?, ?, ?, ?)
  ON CONFLICT(user_id, collection, record_id) DO UPDATE SET
    data = excluded.data,
    updated_at = excluded.updated_at,
    deleted = excluded.deleted,
    seq = excluded.seq
  WHERE excluded.updated_at >= records.updated_at
`;

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  'Access-Control-Max-Age': '86400',
};

// ============================================================
// 基础工具
// ============================================================

class HttpError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

const encoder = new TextEncoder();
const decoder = new TextDecoder();

function json(data, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...CORS_HEADERS,
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      ...extraHeaders,
    },
  });
}

function bytesLength(text) {
  return encoder.encode(text).length;
}

function getSecret(env) {
  const secret = env ? env.AUTH_SECRET : '';
  if (typeof secret !== 'string' || secret.length < 16) {
    // 没有配置 AUTH_SECRET 时直接失败（fail closed），避免用空密钥签发 token
    throw new HttpError(500, 'SERVER_MISCONFIGURED', '服务端未配置 AUTH_SECRET（至少 16 位）');
  }
  return secret;
}

function getDb(env) {
  if (!env || !env.DB) {
    throw new HttpError(500, 'SERVER_MISCONFIGURED', '服务端未绑定 D1 数据库（变量名 DB）');
  }
  return env.DB;
}

function getBucket(env) {
  if (!env || !env.BUCKET) {
    // 501：客户端据此降级为「仅同步文字」，不阻塞普通数据同步
    throw new HttpError(501, 'R2_NOT_CONFIGURED', '服务端未绑定 R2 存储（变量名 BUCKET）');
  }
  return env.BUCKET;
}

/** 对象 key 强制加上用户前缀，实现按用户隔离 */
function fileKey(userId, name) {
  return `u/${userId}/${name}`;
}

function validateFileName(value) {
  const name = typeof value === 'string' ? value : '';
  if (!FILE_NAME_RE.test(name) || name.includes('..')) {
    throw new HttpError(400, 'INVALID_FILE_NAME', '文件名不合法');
  }
  return name;
}

function validateImageContentType(value) {
  const ct = typeof value === 'string' ? value.split(';')[0].trim().toLowerCase() : '';
  if (!ALLOWED_IMAGE_TYPES.has(ct)) {
    throw new HttpError(415, 'UNSUPPORTED_MEDIA_TYPE', '仅支持 jpeg / png / gif / webp / bmp / heic / heif 图片');
  }
  return ct;
}

/** 读取并校验 JSON 请求体（必须是对象） */
async function readJson(request) {
  const declared = Number(request.headers.get('content-length') || 0);
  if (declared > MAX_BODY_BYTES) {
    throw new HttpError(413, 'PAYLOAD_TOO_LARGE', '请求体过大');
  }
  const text = await request.text();
  if (!text) return {};
  if (bytesLength(text) > MAX_BODY_BYTES) {
    throw new HttpError(413, 'PAYLOAD_TOO_LARGE', '请求体过大');
  }
  let parsed;
  try {
    parsed = JSON.parse(text);
  } catch {
    throw new HttpError(400, 'INVALID_JSON', '请求体不是合法的 JSON');
  }
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
    throw new HttpError(400, 'INVALID_BODY', '请求体必须是 JSON 对象');
  }
  return parsed;
}

function toNonNegInt(value, fallback) {
  // 注意：Number(null) === 0，缺省参数必须走 fallback
  if (value === null || value === undefined || value === '') return fallback;
  const n = Number(value);
  if (!Number.isFinite(n) || n < 0) return fallback;
  return Math.floor(n);
}

function clampInt(value, min, max) {
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

// ============================================================
// 编码 / 加密辅助
// ============================================================

function bytesToHex(bytes) {
  let out = '';
  for (const b of bytes) out += b.toString(16).padStart(2, '0');
  return out;
}

function hexToBytes(hex) {
  const out = new Uint8Array(hex.length / 2);
  for (let i = 0; i < out.length; i++) {
    out[i] = parseInt(hex.substr(i * 2, 2), 16);
  }
  return out;
}

function bytesToB64Url(bytes) {
  let binary = '';
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function b64UrlToBytes(str) {
  let s = str.replace(/-/g, '+').replace(/_/g, '/');
  while (s.length % 4) s += '=';
  const binary = atob(s);
  const out = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) out[i] = binary.charCodeAt(i);
  return out;
}

function encodeJsonB64Url(obj) {
  return bytesToB64Url(encoder.encode(JSON.stringify(obj)));
}

function decodeJsonB64Url(str) {
  return JSON.parse(decoder.decode(b64UrlToBytes(str)));
}

/** 定长比较，避免按字符提前返回带来的计时侧信道 */
function timingSafeEqual(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

/** PBKDF2-SHA256 派生 256 位密钥，返回 hex */
async function hashPassword(password, saltHex, iterations) {
  const keyMaterial = await crypto.subtle.importKey(
    'raw',
    encoder.encode(password),
    'PBKDF2',
    false,
    ['deriveBits'],
  );
  const bits = await crypto.subtle.deriveBits(
    {
      name: 'PBKDF2',
      hash: 'SHA-256',
      salt: hexToBytes(saltHex),
      iterations,
    },
    keyMaterial,
    256,
  );
  return bytesToHex(new Uint8Array(bits));
}

async function hmacSign(data, secret) {
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, encoder.encode(data));
  return bytesToB64Url(new Uint8Array(sig));
}

/** 签发 HS256 JWT：payload = { sub: 用户id, tv: token_version, iat, exp } */
async function signToken(user, secret) {
  const nowSec = Math.floor(Date.now() / 1000);
  const header = encodeJsonB64Url({ alg: 'HS256', typ: 'JWT' });
  const payload = encodeJsonB64Url({
    sub: user.id,
    tv: Number(user.token_version || 0),
    iat: nowSec,
    exp: nowSec + Math.floor(TOKEN_TTL_MS / 1000),
  });
  const data = `${header}.${payload}`;
  const signature = await hmacSign(data, secret);
  return `${data}.${signature}`;
}

/** 校验 token 的格式、签名与过期时间；失败统一抛 401 */
async function verifyToken(token, secret) {
  const parts = token.split('.');
  if (parts.length !== 3) throw new HttpError(401, 'UNAUTHORIZED', '登录凭证格式错误');
  const [header, payload, signature] = parts;
  const expected = await hmacSign(`${header}.${payload}`, secret);
  if (!timingSafeEqual(signature, expected)) {
    throw new HttpError(401, 'UNAUTHORIZED', '登录凭证无效');
  }
  let decoded;
  try {
    const head = decodeJsonB64Url(header);
    if (head.alg !== 'HS256') throw new Error('bad alg');
    decoded = decodeJsonB64Url(payload);
  } catch {
    throw new HttpError(401, 'UNAUTHORIZED', '登录凭证无效');
  }
  const nowSec = Math.floor(Date.now() / 1000);
  if (!decoded || typeof decoded.sub !== 'string' || !Number.isFinite(decoded.exp) || decoded.exp <= nowSec) {
    throw new HttpError(401, 'TOKEN_EXPIRED', '登录已过期，请重新登录');
  }
  return decoded;
}

// ============================================================
// 鉴权：所有受保护接口都先经过这里
// ============================================================

async function authenticate(request, env) {
  const header = (request.headers.get('authorization') || '').trim();
  const match = /^Bearer\s+(.+)$/i.exec(header);
  if (!match) {
    throw new HttpError(401, 'UNAUTHORIZED', '未登录，请先登录后再请求');
  }
  const secret = getSecret(env);
  const db = getDb(env);
  const payload = await verifyToken(match[1].trim(), secret);

  // 用户 id 只认 token 里的 sub，并回库校验 token_version（用于「退出全部设备」）
  const user = await db
    .prepare('SELECT id, email, token_version, created_at FROM users WHERE id = ?')
    .bind(payload.sub)
    .first();
  if (!user) throw new HttpError(401, 'UNAUTHORIZED', '账号不存在或登录已失效');
  if (Number(user.token_version) !== Number(payload.tv)) {
    throw new HttpError(401, 'TOKEN_REVOKED', '登录已失效，请重新登录');
  }
  return {
    id: user.id,
    email: user.email,
    tokenVersion: Number(user.token_version),
    createdAt: Number(user.created_at),
  };
}

// ============================================================
// 频率限制（单 isolate 内存滑窗，部署多实例时按实例分别计数，作为基础防爆破）
// ============================================================

const throttleBuckets = new Map();

function clientIp(request) {
  return (
    request.headers.get('cf-connecting-ip') ||
    request.headers.get('x-forwarded-for') ||
    'unknown'
  );
}

function pruneThrottle(now) {
  if (throttleBuckets.size < 5000) return;
  for (const [key, bucket] of throttleBuckets) {
    if (bucket.resetAt <= now) throttleBuckets.delete(key);
  }
}

/** 检查是否已超过限制；超限抛 429 */
function assertNotThrottled(key, max, windowMs) {
  const now = Date.now();
  pruneThrottle(now);
  const bucket = throttleBuckets.get(key);
  if (!bucket || bucket.resetAt <= now) return;
  if (bucket.count >= max) {
    const retryAfter = Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
    throw new HttpError(429, 'TOO_MANY_REQUESTS', `操作过于频繁，请 ${retryAfter} 秒后再试`);
  }
  void windowMs;
}

/** 记录一次失败 / 请求 */
function hitThrottle(key, windowMs) {
  const now = Date.now();
  const bucket = throttleBuckets.get(key);
  if (!bucket || bucket.resetAt <= now) {
    throttleBuckets.set(key, { count: 1, resetAt: now + windowMs });
  } else {
    bucket.count += 1;
  }
}

function clearThrottle(key) {
  throttleBuckets.delete(key);
}

// ============================================================
// 参数校验
// ============================================================

function normalizeEmail(value) {
  const email = typeof value === 'string' ? value.trim().toLowerCase() : '';
  if (!email || email.length > 254 || !EMAIL_RE.test(email)) {
    throw new HttpError(400, 'INVALID_EMAIL', '邮箱格式不正确');
  }
  return email;
}

function validatePassword(value) {
  if (typeof value !== 'string' || value.length < MIN_PASSWORD_LEN || value.length > MAX_PASSWORD_LEN) {
    throw new HttpError(400, 'INVALID_PASSWORD', `密码长度需为 ${MIN_PASSWORD_LEN}-${MAX_PASSWORD_LEN} 位`);
  }
  return value;
}

function validateCollection(value) {
  const collection = typeof value === 'string' ? value : '';
  if (!COLLECTION_RE.test(collection)) {
    throw new HttpError(400, 'INVALID_COLLECTION', 'collection 不合法');
  }
  return collection;
}

function validateRecordId(value) {
  const id = typeof value === 'string' ? value : '';
  if (!RECORD_ID_RE.test(id)) {
    throw new HttpError(400, 'INVALID_RECORD_ID', '记录 id 不合法');
  }
  return id;
}

function validateUpdatedAt(value) {
  let t = Number(value);
  const now = Date.now();
  if (!Number.isFinite(t) || t <= 0) t = now;
  if (t > now + MAX_FUTURE_SKEW_MS) t = now; // 防止异常时钟把记录锁死在「未来」
  return Math.floor(t);
}

/** 校验单条推送记录，返回规范化后的对象 */
function validateChange(raw) {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) {
    throw new HttpError(400, 'INVALID_CHANGE', 'changes 中存在非法记录');
  }
  const collection = validateCollection(raw.collection);
  const id = validateRecordId(raw.id);
  const deleted = raw.deleted === true;
  let data = {};
  if (!deleted) {
    if (!raw.data || typeof raw.data !== 'object' || Array.isArray(raw.data)) {
      throw new HttpError(400, 'INVALID_DATA', '记录 data 必须是 JSON 对象');
    }
    const text = JSON.stringify(raw.data);
    if (bytesLength(text) > MAX_RECORD_BYTES) {
      throw new HttpError(413, 'RECORD_TOO_LARGE', '单条记录数据过大');
    }
    data = JSON.parse(text);
  }
  return { collection, id, data, updatedAt: validateUpdatedAt(raw.updatedAt), deleted };
}

function rowToChange(row) {
  let data = {};
  try {
    const parsed = JSON.parse(row.data || '{}');
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) data = parsed;
  } catch {
    data = {};
  }
  return {
    collection: row.collection,
    id: row.record_id,
    data,
    updatedAt: Number(row.updated_at),
    deleted: Number(row.deleted) === 1,
    seq: Number(row.seq),
  };
}

// ============================================================
// 数据库辅助（全部强制带 user_id 条件）
// ============================================================

/** 给指定用户分配 n 个连续递增的 seq，返回分配后的最大 seq */
async function allocSeq(env, userId, n) {
  const db = getDb(env);
  let row = await db
    .prepare('UPDATE user_seq SET seq = seq + ? WHERE user_id = ? RETURNING seq')
    .bind(n, userId)
    .first();
  if (!row) {
    // 正常注册时已写入 user_seq，这里只是兜底
    await db.prepare('INSERT OR IGNORE INTO user_seq (user_id, seq) VALUES (?, 0)').bind(userId).run();
    row = await db
      .prepare('UPDATE user_seq SET seq = seq + ? WHERE user_id = ? RETURNING seq')
      .bind(n, userId)
      .first();
  }
  return Number(row.seq);
}

async function selectRecord(db, userId, collection, id) {
  return db
    .prepare(`${RECORD_COLUMNS} WHERE user_id = ? AND collection = ? AND record_id = ?`)
    .bind(userId, collection, id)
    .first();
}

// ============================================================
// 账号相关接口
// ============================================================

async function handleRegister(request, env) {
  const secret = getSecret(env);
  const db = getDb(env);
  const regKey = `register:${clientIp(request)}`;
  assertNotThrottled(regKey, REGISTER_MAX_PER_IP, REGISTER_WINDOW_MS);
  const body = await readJson(request);
  const email = normalizeEmail(body.email);
  const password = validatePassword(body.password);
  hitThrottle(regKey, REGISTER_WINDOW_MS);

  const existing = await db.prepare('SELECT id FROM users WHERE email = ?').bind(email).first();
  if (existing) {
    throw new HttpError(409, 'EMAIL_EXISTS', '该邮箱已注册，请直接登录');
  }

  const salt = bytesToHex(crypto.getRandomValues(new Uint8Array(16)));
  const passwordHash = await hashPassword(password, salt, PBKDF2_ITERATIONS);
  const id = crypto.randomUUID();
  const now = Date.now();

  try {
    // 用户与序号计数器在同一事务中写入
    await db.batch([
      db
        .prepare(
          `INSERT INTO users (id, email, password_hash, password_salt, iterations, token_version, created_at)
           VALUES (?, ?, ?, ?, ?, 0, ?)`,
        )
        .bind(id, email, passwordHash, salt, PBKDF2_ITERATIONS, now),
      db.prepare('INSERT INTO user_seq (user_id, seq) VALUES (?, 0)').bind(id),
    ]);
  } catch (err) {
    if (String(err && err.message).includes('UNIQUE')) {
      throw new HttpError(409, 'EMAIL_EXISTS', '该邮箱已注册，请直接登录');
    }
    throw err;
  }

  const token = await signToken({ id, token_version: 0 }, secret);
  return json(
    {
      token,
      expiresAt: now + TOKEN_TTL_MS,
      user: { id, email, createdAt: now },
    },
    201,
  );
}

async function handleLogin(request, env) {
  const secret = getSecret(env);
  const db = getDb(env);
  const body = await readJson(request);
  const email = typeof body.email === 'string' ? body.email.trim().toLowerCase() : '';
  const password = typeof body.password === 'string' ? body.password : '';
  if (!email || !password) {
    throw new HttpError(400, 'INVALID_PARAMS', '请输入邮箱和密码');
  }

  // 防在线爆破：同一 IP + 邮箱 10 分钟内最多失败 10 次
  const loginKey = `login:${clientIp(request)}:${email}`;
  assertNotThrottled(loginKey, LOGIN_MAX_FAILURES, LOGIN_WINDOW_MS);

  const row = await db
    .prepare('SELECT id, email, password_hash, password_salt, iterations, token_version, created_at FROM users WHERE email = ?')
    .bind(email)
    .first();
  // 邮箱不存在与密码错误返回同样的提示，避免账号枚举
  if (!row) {
    hitThrottle(loginKey, LOGIN_WINDOW_MS);
    throw new HttpError(401, 'INVALID_CREDENTIALS', '邮箱或密码错误');
  }
  const computed = await hashPassword(password, row.password_salt, Number(row.iterations) || PBKDF2_ITERATIONS);
  if (!timingSafeEqual(computed, row.password_hash)) {
    hitThrottle(loginKey, LOGIN_WINDOW_MS);
    throw new HttpError(401, 'INVALID_CREDENTIALS', '邮箱或密码错误');
  }
  clearThrottle(loginKey);

  const user = { id: row.id, email: row.email, token_version: Number(row.token_version) };
  const token = await signToken(user, secret);
  const now = Date.now();
  return json({
    token,
    expiresAt: now + TOKEN_TTL_MS,
    user: { id: row.id, email: row.email, createdAt: Number(row.created_at) },
  });
}

async function handleLogout(request, env, user) {
  // 轻量方案：默认无状态，客户端丢弃 token 即完成登出；
  // 传入 { all: true } 时递增 token_version，使该用户此前签发的全部 token 立刻失效。
  let body = {};
  try {
    body = await readJson(request);
  } catch {
    body = {};
  }
  if (body.all === true) {
    const db = getDb(env);
    await db.prepare('UPDATE users SET token_version = token_version + 1 WHERE id = ?').bind(user.id).run();
  }
  return json({ ok: true, all: body.all === true });
}

/**
 * 注销账号：校验密码后删除该用户的全部同步记录、序号计数器、账号本身与 R2 附件。
 * 不可恢复。客户端注销成功后应清空本地数据并清除登录态。
 */
async function handleDeleteAccount(request, env, user) {
  const db = getDb(env);
  const body = await readJson(request);
  const password = typeof body.password === 'string' ? body.password : '';
  if (!password) {
    throw new HttpError(400, 'INVALID_PARAMS', '请输入密码确认注销');
  }
  const key = `delete-account:${user.id}`;
  assertNotThrottled(key, ACCOUNT_DELETE_MAX_FAILURES, ACCOUNT_DELETE_WINDOW_MS);

  const row = await db
    .prepare('SELECT password_hash, password_salt, iterations FROM users WHERE id = ?')
    .bind(user.id)
    .first();
  if (!row) throw new HttpError(401, 'UNAUTHORIZED', '账号不存在或登录已失效');
  const computed = await hashPassword(password, row.password_salt, Number(row.iterations) || PBKDF2_ITERATIONS);
  if (!timingSafeEqual(computed, row.password_hash)) {
    hitThrottle(key, ACCOUNT_DELETE_WINDOW_MS);
    throw new HttpError(403, 'INVALID_PASSWORD', '密码错误');
  }

  // 先清理 R2 附件（未绑定 R2 时跳过）
  if (env && env.BUCKET) {
    const prefix = `u/${user.id}/`;
    try {
      for (let page = 0; page < 50; page++) {
        const listed = await env.BUCKET.list({ prefix, limit: 1000 });
        const objects = (listed && listed.objects) || [];
        for (const obj of objects) {
          if (obj && typeof obj.key === 'string' && obj.key.startsWith(prefix)) {
            await env.BUCKET.delete(obj.key);
          }
        }
        if (!listed || !listed.truncated) break;
      }
    } catch (err) {
      console.error('[cabbbage-sync] 注销时清理附件失败:', err && err.message ? err.message : err);
    }
  }

  await db.batch([
    db.prepare('DELETE FROM records WHERE user_id = ?').bind(user.id),
    db.prepare('DELETE FROM user_seq WHERE user_id = ?').bind(user.id),
    db.prepare('DELETE FROM users WHERE id = ?').bind(user.id),
  ]);
  return json({ ok: true });
}

// ============================================================
// 同步接口（核心）
// ============================================================

async function handleSync(request, env, user) {
  const db = getDb(env);
  const body = await readJson(request);
  const since = toNonNegInt(body.since, 0);
  const rawChanges = body.changes === undefined ? [] : body.changes;
  if (!Array.isArray(rawChanges)) {
    throw new HttpError(400, 'INVALID_CHANGES', 'changes 必须是数组');
  }
  if (rawChanges.length > MAX_RECORDS_PER_PUSH) {
    throw new HttpError(400, 'BATCH_TOO_LARGE', `单次最多推送 ${MAX_RECORDS_PER_PUSH} 条记录`);
  }
  const changes = rawChanges.map(validateChange);

  // ---------- 1) 推送本地变更（带 user_id 过滤 + LWW 冲突检测） ----------
  const conflicts = [];
  if (changes.length > 0) {
    const maxSeq = await allocSeq(env, user.id, changes.length);
    const baseSeq = maxSeq - changes.length + 1;
    const statements = changes.map((c, i) =>
      db
        .prepare(UPSERT_RECORD_SQL)
        .bind(user.id, c.collection, c.id, JSON.stringify(c.data), c.updatedAt, c.deleted ? 1 : 0, baseSeq + i),
    );
    const results = await db.batch(statements);
    for (let i = 0; i < changes.length; i++) {
      const applied = Number(results && results[i] && results[i].meta ? results[i].meta.changes : 0) > 0;
      if (!applied) {
        // 服务端版本更新：回传当前版本，客户端以服务端为准
        const row = await selectRecord(db, user.id, changes[i].collection, changes[i].id);
        if (row) conflicts.push(rowToChange(row));
      }
    }
  }

  // ---------- 2) 拉取 since 之后的全部变更（含自己刚推送的回声，客户端幂等处理） ----------
  const pull = await db
    .prepare(`${RECORD_COLUMNS} WHERE user_id = ? AND seq > ? ORDER BY seq ASC LIMIT ?`)
    .bind(user.id, since, PULL_LIMIT)
    .all();
  const pulled = (pull.results || []).map(rowToChange);
  let cursor = since;
  for (const c of pulled) {
    if (c.seq > cursor) cursor = c.seq;
  }
  return json({
    cursor,
    hasMore: pulled.length === PULL_LIMIT,
    changes: pulled,
    conflicts,
    serverTime: Date.now(),
  });
}

// ============================================================
// 记录 CRUD 接口（全部按 token 用户 id 隔离）
// ============================================================

async function handleListRecords(url, env, user) {
  const db = getDb(env);
  const collectionParam = url.searchParams.get('collection');
  const collection = collectionParam === null ? null : validateCollection(collectionParam);
  const since = toNonNegInt(url.searchParams.get('since'), 0);
  const includeDeleted =
    url.searchParams.get('includeDeleted') === '1' || url.searchParams.get('includeDeleted') === 'true';
  const limit = clampInt(toNonNegInt(url.searchParams.get('limit'), 500), 1, 1000);

  let sql = `${RECORD_COLUMNS} WHERE user_id = ?`;
  const binds = [user.id];
  if (collection !== null) {
    sql += ' AND collection = ?';
    binds.push(collection);
  }
  if (since > 0) {
    sql += ' AND seq > ?';
    binds.push(since);
  }
  if (!includeDeleted) {
    sql += ' AND deleted = 0';
  }
  sql += ' ORDER BY seq ASC LIMIT ?';
  binds.push(limit);

  const res = await db.prepare(sql).bind(...binds).all();
  const records = (res.results || []).map(rowToChange);
  const cursor = records.length > 0 ? records[records.length - 1].seq : since;
  return json({ records, cursor, hasMore: records.length === limit });
}

async function handleGetRecord(env, user, collection, id) {
  const db = getDb(env);
  const row = await selectRecord(db, user.id, validateCollection(collection), validateRecordId(id));
  if (!row) throw new HttpError(404, 'NOT_FOUND', '记录不存在');
  return json({ record: rowToChange(row) });
}

async function handlePutRecord(request, env, user, collection, id) {
  const db = getDb(env);
  const col = validateCollection(collection);
  const recordId = validateRecordId(id);
  const body = await readJson(request);
  if (!body.data || typeof body.data !== 'object' || Array.isArray(body.data)) {
    throw new HttpError(400, 'INVALID_DATA', 'data 必须是 JSON 对象');
  }
  const text = JSON.stringify(body.data);
  if (bytesLength(text) > MAX_RECORD_BYTES) {
    throw new HttpError(413, 'RECORD_TOO_LARGE', '单条记录数据过大');
  }
  const updatedAt = validateUpdatedAt(body.updatedAt);
  const seq = await allocSeq(env, user.id, 1);
  const result = await db
    .prepare(UPSERT_RECORD_SQL)
    .bind(user.id, col, recordId, text, updatedAt, 0, seq)
    .run();
  const applied = Number(result && result.meta ? result.meta.changes : 0) > 0;
  const row = await selectRecord(db, user.id, col, recordId);
  return json({ applied, record: row ? rowToChange(row) : null });
}

async function handleDeleteRecord(url, env, user, collection, id) {
  const db = getDb(env);
  const col = validateCollection(collection);
  const recordId = validateRecordId(id);
  const updatedAt = validateUpdatedAt(url.searchParams.get('updatedAt'));
  const seq = await allocSeq(env, user.id, 1);
  const result = await db
    .prepare(UPSERT_RECORD_SQL)
    .bind(user.id, col, recordId, '{}', updatedAt, 1, seq)
    .run();
  const applied = Number(result && result.meta ? result.meta.changes : 0) > 0;
  const row = await selectRecord(db, user.id, col, recordId);
  return json({ applied, record: row ? rowToChange(row) : null });
}

// ============================================================
// 图片附件接口（Cloudflare R2，按 user.id 前缀隔离）
// ============================================================

async function handleListFiles(env, user, url) {
  const bucket = getBucket(env);
  const prefix = `u/${user.id}/`;
  let limit = toNonNegInt(url.searchParams.get('limit'), 100);
  if (limit < 1) limit = 1;
  if (limit > MAX_LIST_FILES) limit = MAX_LIST_FILES;
  const cursor = url.searchParams.get('cursor') || undefined;
  const listed = await bucket.list({ prefix, limit, cursor });
  const files = [];
  for (const obj of (listed && listed.objects) || []) {
    if (!obj || typeof obj.key !== 'string') continue;
    if (!obj.key.startsWith(prefix)) continue; // 防御：绝不返回其它用户前缀的对象
    const name = obj.key.slice(prefix.length);
    if (!name || name.includes('/')) continue;
    files.push({
      name,
      size: Number(obj.size || 0),
      uploaded: obj.uploaded ? new Date(obj.uploaded).getTime() : 0,
    });
  }
  const nextCursor = listed && listed.truncated && listed.cursor ? String(listed.cursor) : null;
  return json({ files, hasMore: nextCursor !== null, nextCursor });
}

async function userStorageUsage(bucket, prefix) {
  let total = 0;
  let cursor;
  for (let page = 0; page < 20; page++) {
    const listed = await bucket.list({ prefix, limit: 1000, cursor });
    for (const obj of (listed && listed.objects) || []) {
      total += Number(obj && obj.size ? obj.size : 0);
    }
    if (!listed || !listed.truncated) break;
    cursor = listed.cursor;
    if (!cursor) break;
  }
  return total;
}

async function handlePutFile(request, env, user, name) {
  const fileName = validateFileName(name);
  const bucket = getBucket(env);
  const contentType = validateImageContentType(request.headers.get('content-type'));
  const declared = Number(request.headers.get('content-length') || 0);
  if (declared > MAX_FILE_BYTES) {
    throw new HttpError(413, 'FILE_TOO_LARGE', `单个文件不能超过 ${Math.floor(MAX_FILE_BYTES / 1024 / 1024)}MB`);
  }
  const bytes = await request.arrayBuffer();
  if (bytes.byteLength === 0) {
    throw new HttpError(400, 'EMPTY_FILE', '文件内容为空');
  }
  if (bytes.byteLength > MAX_FILE_BYTES) {
    throw new HttpError(413, 'FILE_TOO_LARGE', `单个文件不能超过 ${Math.floor(MAX_FILE_BYTES / 1024 / 1024)}MB`);
  }
  const key = fileKey(user.id, fileName);
  // 每账号总容量配额（覆盖同名文件时扣除旧文件大小）
  try {
    const existing = await bucket.head(key);
    const used = await userStorageUsage(bucket, `u/${user.id}/`);
    const oldSize = existing && existing.size ? Number(existing.size) : 0;
    if (used - oldSize + bytes.byteLength > MAX_USER_STORAGE_BYTES) {
      throw new HttpError(
        413,
        'QUOTA_EXCEEDED',
        `云端图片空间已满（上限 ${Math.floor(MAX_USER_STORAGE_BYTES / 1024 / 1024)}MB），请先清理云端孤儿图片`,
      );
    }
  } catch (err) {
    if (err instanceof HttpError) throw err;
    // 统计容量失败时不阻塞上传（R2 偶发错误）
  }
  await bucket.put(key, bytes, {
    httpMetadata: { contentType },
  });
  return json({ ok: true, name: fileName, size: bytes.byteLength, contentType });
}

async function handleGetFile(request, env, user, name) {
  const fileName = validateFileName(name);
  const bucket = getBucket(env);
  const key = fileKey(user.id, fileName);
  if (request.method.toUpperCase() === 'HEAD') {
    const meta = await bucket.head(key);
    if (!meta) {
      return new Response(null, {
        status: 404,
        headers: { ...CORS_HEADERS, 'Cache-Control': 'private, no-store' },
      });
    }
    return new Response(null, {
      status: 200,
      headers: {
        ...CORS_HEADERS,
        'Content-Type': (meta.httpMetadata && meta.httpMetadata.contentType) || 'application/octet-stream',
        'Content-Length': String(meta.size),
        'Cache-Control': 'private, no-store',
      },
    });
  }
  const obj = await bucket.get(key);
  if (!obj) {
    throw new HttpError(404, 'FILE_NOT_FOUND', '文件不存在');
  }
  return new Response(obj.body, {
    status: 200,
    headers: {
      ...CORS_HEADERS,
      'Content-Type': (obj.httpMetadata && obj.httpMetadata.contentType) || 'application/octet-stream',
      'Content-Length': String(obj.size),
      'Cache-Control': 'private, no-store',
    },
  });
}

async function handleDeleteFile(env, user, name) {
  const fileName = validateFileName(name);
  const bucket = getBucket(env);
  await bucket.delete(fileKey(user.id, fileName));
  return json({ ok: true });
}

// ============================================================
// AI 日记总结（智谱 GLM Flash）
// ============================================================

// 单用户滑动窗口计数（单 isolate 内存计数，作为基础防刷；重启后清零，不影响正常使用）
const aiUsageBuckets = new Map();

function hitAiQuota(userId) {
  const now = Date.now();
  if (aiUsageBuckets.size > 2000) {
    for (const [key, bucket] of aiUsageBuckets) {
      if (bucket.resetAt <= now) aiUsageBuckets.delete(key);
    }
  }
  const bucket = aiUsageBuckets.get(userId);
  if (!bucket || bucket.resetAt <= now) {
    aiUsageBuckets.set(userId, { count: 1, resetAt: now + AI_WINDOW_MS });
    return;
  }
  if (bucket.count >= AI_MAX_PER_WINDOW) {
    throw new HttpError(429, 'AI_QUOTA_EXCEEDED', 'AI 总结次数有点多，休息一会儿再试吧');
  }
  bucket.count += 1;
}

function getZhipuApiKey(env) {
  const apiKey = env && typeof env.ZHIPU_API_KEY === 'string' ? env.ZHIPU_API_KEY.trim() : '';
  if (!apiKey) {
    throw new HttpError(503, 'AI_NOT_CONFIGURED', '服务端尚未配置智谱 API Key（ZHIPU_API_KEY）');
  }
  return apiKey;
}

function getAiModel(env) {
  return (env && typeof env.AI_MODEL === 'string' && env.AI_MODEL.trim()) || AI_DEFAULT_MODEL;
}

/** 调用智谱 GLM 对话接口并返回助手回复正文（失败时抛出统一的 HttpError） */
async function callZhipuChat(apiKey, model, messages, { temperature = 0.5, maxTokens = AI_MAX_OUTPUT_TOKENS } = {}) {
  let resp;
  try {
    resp = await fetch(AI_API_URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model,
        messages,
        temperature,
        max_tokens: maxTokens,
        stream: false,
      }),
      signal: AbortSignal.timeout(AI_UPSTREAM_TIMEOUT_MS),
    });
  } catch (err) {
    console.error('[cabbbage-sync] ai upstream fetch failed:', err && err.message ? err.message : err);
    throw new HttpError(502, 'AI_UPSTREAM_UNAVAILABLE', 'AI 服务暂时连不上，请稍后再试');
  }

  let data = null;
  try {
    data = await resp.json();
  } catch {
    data = null;
  }

  if (!resp.ok) {
    console.error('[cabbbage-sync] ai upstream error:', resp.status, data && data.error ? JSON.stringify(data.error) : '');
    if (resp.status === 429) {
      throw new HttpError(429, 'AI_RATE_LIMITED', 'AI 服务繁忙，请稍后再试');
    }
    if (resp.status === 401 || resp.status === 403) {
      throw new HttpError(502, 'AI_AUTH_FAILED', 'AI 服务鉴权失败，请检查 Worker 的 ZHIPU_API_KEY 是否正确');
    }
    if (resp.status === 400) {
      throw new HttpError(502, 'AI_BAD_REQUEST', 'AI 请求被拒绝，请检查模型名称 AI_MODEL 是否可用');
    }
    throw new HttpError(502, 'AI_UPSTREAM_ERROR', 'AI 服务暂时不可用，请稍后再试');
  }

  const message = data && data.choices && data.choices[0] && data.choices[0].message;
  return message && typeof message.content === 'string' ? message.content.trim() : '';
}

async function handleAiSummary(request, env, user) {
  const apiKey = getZhipuApiKey(env);

  const body = await readJson(request);
  const rawContent = typeof body.content === 'string' ? body.content.trim() : '';
  const date = typeof body.date === 'string' ? body.date.trim().slice(0, 20) : '';
  if (!rawContent) {
    throw new HttpError(400, 'EMPTY_CONTENT', '这一天还没有可总结的内容');
  }
  const content = rawContent.length > AI_MAX_INPUT_CHARS
    ? `${rawContent.slice(0, AI_MAX_INPUT_CHARS)}\n……（内容较长，已截断）`
    : rawContent;

  hitAiQuota(user.id);

  const model = getAiModel(env);
  const userPrompt = (date ? `日期：${date}\n` : '') + `以下是这一天的记录：\n${content}`;
  const summary = await callZhipuChat(apiKey, model, [
    { role: 'system', content: AI_SYSTEM_PROMPT },
    { role: 'user', content: userPrompt },
  ]);
  if (!summary) {
    throw new HttpError(502, 'AI_EMPTY_RESULT', 'AI 没有返回总结内容，请稍后重试');
  }
  return json({ summary, model });
}

/** 解析模型返回的热量 JSON（容忍 ```json 代码块与前后废话）；解析失败返回 null */
function parseCalorieResult(raw) {
  let text = String(raw || '').trim();
  if (!text) return null;
  text = text.replace(/^```(?:json)?\s*/i, '').replace(/```\s*$/, '').trim();
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start < 0 || end <= start) return null;
  let parsed = null;
  try {
    parsed = JSON.parse(text.slice(start, end + 1));
  } catch {
    return null;
  }
  if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return null;
  const readKcal = (value) => {
    const n = Number(value);
    if (!Number.isFinite(n) || n <= 0) return 0;
    return Math.min(20000, Math.round(n));
  };
  return {
    breakfast: readKcal(parsed.breakfast),
    lunch: readKcal(parsed.lunch),
    dinner: readKcal(parsed.dinner),
  };
}

async function handleAiCalories(request, env, user) {
  const apiKey = getZhipuApiKey(env);

  const body = await readJson(request);
  const date = typeof body.date === 'string' ? body.date.trim().slice(0, 20) : '';
  const rawMeals = body.meals && typeof body.meals === 'object' && !Array.isArray(body.meals)
    ? body.meals
    : {};
  const readMeal = (value) =>
    typeof value === 'string' ? value.trim().slice(0, AI_CALORIE_MAX_INPUT_CHARS) : '';
  const meals = {
    breakfast: readMeal(rawMeals.breakfast),
    lunch: readMeal(rawMeals.lunch),
    dinner: readMeal(rawMeals.dinner),
  };
  if (!meals.breakfast && !meals.lunch && !meals.dinner) {
    throw new HttpError(400, 'EMPTY_CONTENT', '这一天还没有可分析的食物内容');
  }

  hitAiQuota(user.id);

  const model = getAiModel(env);
  const userPrompt =
    (date ? `日期：${date}\n` : '') +
    `早餐：${meals.breakfast || '未填写'}\n午餐：${meals.lunch || '未填写'}\n晚餐：${meals.dinner || '未填写'}`;
  const content = await callZhipuChat(
    apiKey,
    model,
    [
      { role: 'system', content: AI_CALORIE_SYSTEM_PROMPT },
      { role: 'user', content: userPrompt },
    ],
    { temperature: 0.2, maxTokens: 300 },
  );
  const parsed = parseCalorieResult(content);
  if (!parsed) {
    console.error('[cabbbage-sync] ai calorie bad response:', String(content || '').slice(0, 200));
    throw new HttpError(502, 'AI_BAD_RESPONSE', 'AI 热量分析结果异常，请稍后重试');
  }
  // 未填写的那一餐强制记 0，避免模型自行脑补
  const result = {
    breakfast: meals.breakfast ? parsed.breakfast : 0,
    lunch: meals.lunch ? parsed.lunch : 0,
    dinner: meals.dinner ? parsed.dinner : 0,
  };
  return json({
    meals: result,
    total: result.breakfast + result.lunch + result.dinner,
    model,
  });
}

// ============================================================
// 路由入口
// ============================================================

function methodNotAllowed() {
  return new HttpError(405, 'METHOD_NOT_ALLOWED', '请求方法不支持');
}

export default {
  async fetch(request, env) {
    if (request.method.toUpperCase() === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }
    try {
      const url = new URL(request.url);
      const path = url.pathname.replace(/\/+$/, '') || '/';
      const method = request.method.toUpperCase();

      if (path === '/' || path === '/api') {
        return json({
          name: 'cabbbage-sync',
          ok: true,
          endpoints: [
            'GET /api/health',
            'POST /api/auth/register',
            'POST /api/auth/login',
            'POST /api/auth/logout',
            'POST /api/account/delete',
            'GET /api/me',
            'POST /api/sync',
            'GET /api/records',
            'GET /api/records/:collection/:id',
            'PUT /api/records/:collection/:id',
            'DELETE /api/records/:collection/:id',
            'GET /api/files',
            'PUT /api/files/:name',
            'GET /api/files/:name',
            'HEAD /api/files/:name',
            'DELETE /api/files/:name',
            'POST /api/ai/summary',
            'POST /api/ai/calories',
          ],
        });
      }

      if (path === '/api/health') {
        if (method !== 'GET') throw methodNotAllowed();
        return json({ ok: true, time: Date.now() });
      }

      // 公开接口：注册 / 登录
      if (path === '/api/auth/register') {
        if (method !== 'POST') throw methodNotAllowed();
        return await handleRegister(request, env);
      }
      if (path === '/api/auth/login') {
        if (method !== 'POST') throw methodNotAllowed();
        return await handleLogin(request, env);
      }

      // 以下全部接口必须先通过身份校验；user.id 只来自 token
      const user = await authenticate(request, env);

      if (path === '/api/auth/logout') {
        if (method !== 'POST') throw methodNotAllowed();
        return await handleLogout(request, env, user);
      }
      if (path === '/api/account/delete') {
        if (method !== 'POST') throw methodNotAllowed();
        return await handleDeleteAccount(request, env, user);
      }
      if (path === '/api/me') {
        if (method !== 'GET') throw methodNotAllowed();
        return json({ user: { id: user.id, email: user.email, createdAt: user.createdAt } });
      }
      if (path === '/api/sync') {
        if (method !== 'POST') throw methodNotAllowed();
        return await handleSync(request, env, user);
      }
      if (path === '/api/records') {
        if (method !== 'GET') throw methodNotAllowed();
        return await handleListRecords(url, env, user);
      }
      if (path.startsWith('/api/records/')) {
        const rest = path.slice('/api/records/'.length).split('/');
        if (rest.length === 2) {
          let collection = '';
          let id = '';
          try {
            collection = decodeURIComponent(rest[0]);
            id = decodeURIComponent(rest[1]);
          } catch {
            throw new HttpError(400, 'INVALID_PATH', '路径参数不合法');
          }
          if (method === 'GET') return await handleGetRecord(env, user, collection, id);
          if (method === 'PUT') return await handlePutRecord(request, env, user, collection, id);
          if (method === 'DELETE') return await handleDeleteRecord(url, env, user, collection, id);
          throw methodNotAllowed();
        }
      }

      if (path === '/api/ai/summary') {
        if (method !== 'POST') throw methodNotAllowed();
        return await handleAiSummary(request, env, user);
      }

      if (path === '/api/ai/calories') {
        if (method !== 'POST') throw methodNotAllowed();
        return await handleAiCalories(request, env, user);
      }

      if (path === '/api/files') {
        if (method !== 'GET') throw methodNotAllowed();
        return await handleListFiles(env, user, url);
      }

      if (path.startsWith('/api/files/')) {
        const rawName = path.slice('/api/files/'.length);
        if (!rawName || rawName.includes('/')) {
          throw new HttpError(400, 'INVALID_FILE_NAME', '文件名不合法');
        }
        let name = '';
        try {
          name = decodeURIComponent(rawName);
        } catch {
          throw new HttpError(400, 'INVALID_FILE_NAME', '文件名不合法');
        }
        if (method === 'PUT') return await handlePutFile(request, env, user, name);
        if (method === 'GET' || method === 'HEAD') return await handleGetFile(request, env, user, name);
        if (method === 'DELETE') return await handleDeleteFile(env, user, name);
        throw methodNotAllowed();
      }

      throw new HttpError(404, 'NOT_FOUND', '接口不存在');
    } catch (err) {
      if (err instanceof HttpError) {
        const headers = err.status === 401 ? { 'WWW-Authenticate': 'Bearer' } : {};
        return json({ error: { code: err.code, message: err.message } }, err.status, headers);
      }
      console.error('[cabbbage-sync] unhandled error:', err && err.stack ? err.stack : err);
      return json({ error: { code: 'INTERNAL_ERROR', message: '服务器内部错误' } }, 500);
    }
  },
};
