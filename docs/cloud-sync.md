# Cabbbage 云端同步（Cloudflare Workers + D1）

> 目标：在**不引入任何付费服务**的前提下，为 App 增加用户注册 / 登录 / 登出与跨设备数据同步；
> 本地数据仍可离线读写，网络恢复后自动同步；不同用户的数据在服务端严格按 `user_id` 隔离。

## 当前部署配置（2026-12-23）

| 项目 | 值 |
| --- | --- |
| Worker 名称 | `cabbbage-sync` |
| App 访问地址（`CloudConfig.baseUrl`） | `https://cabbbage-sync.ixxj.com`（`ixxj.com` 自定义域名，Cloudflare 自动管理 DNS 与证书） |
| D1 数据库 | `cabbbage-db`（`database_id` 见 `cloudflare/wrangler.toml`） |
| JWT 密钥 | 已通过 `wrangler secret put AUTH_SECRET` 写入 Cloudflare，不保存在仓库 |
| 备用地址 | `https://cabbbage-sync.lintex.workers.dev`（国内网络常无法直连，仅供海外/调试） |

> 国内网络下 `*.workers.dev` 存在 DNS 污染/不可达，因此正式地址使用自定义域名 `cabbbage-sync.ixxj.com`。
> 已验证：`GET /api/health` 返回 `{"ok":true,...}`，未登录访问 `/api/sync` 返回 401，注册 → 推送 → 拉取链路正常，测试账号与记录已清理。
> 重新部署：在 `cloudflare/` 目录执行 `npx wrangler deploy`（或 `npm install` 后用 `./node_modules/.bin/wrangler deploy`）。

## 1. 方案总览

```text
Flutter App（本地优先）
 ├─ 本地数据：Isar（Note / Marathon）+ GetStorage（健康 / 清单 / 语录 / 课表 / 赛事扩展 / 设置）
 ├─ CloudAuthService：注册 / 登录 / 登出，token 持久化在 GetStorage（重启免登录）
 ├─ CloudSyncService：本地快照 ↔ 影子状态做差分 → 分批 POST /api/sync → 拉取远端变更写回本地
 │                    网络失败按 10s / 30s / 1m / 3m / 5m 退避自动重试；回前台、每 45s 也会同步
 └─ CloudApi（dart:io HttpClient，无额外依赖）
              │  HTTPS + Authorization: Bearer <token>
              ▼
Cloudflare Worker（cloudflare/src/index.js，零依赖）
 ├─ /api/auth/*   注册、登录（PBKDF2-SHA256 + 盐）、登出
 ├─ /api/me       当前用户
 ├─ /api/sync     推送本地变更 + 拉取 since 之后的变更（LWW 冲突裁决）
 └─ /api/records  记录 CRUD（列表 / 单条查 / 改 / 软删）
              │  D1 binding: env.DB（SQL 全部带 user_id = ? 过滤，user_id 只来自 token）
              ▼
Cloudflare D1（SQLite）：users / user_seq / records
```

交付物位置：

| 内容 | 路径 |
| --- | --- |
| D1 建表 SQL | `cloudflare/schema.sql` |
| Worker 完整代码 | `cloudflare/src/index.js` |
| Worker 配置 / 依赖 | `cloudflare/wrangler.toml`、`cloudflare/package.json`、`cloudflare/.dev.vars.example` |
| Worker 端到端测试（Node 22） | `cloudflare/test/worker.test.mjs` |
| Flutter 接入层 | `lib/services/cloud/`（`cloud_config` / `cloud_models` / `cloud_api` / `cloud_auth_service` / `cloud_adapters` / `cloud_sync_service`） |
| 登录 / 同步页面 | `lib/pages/cloud_sync_page.dart`（路由 `/cloud`，设置页「云端同步」进入） |

数据格式：所有业务实体统一存进 `records` 表（`user_id + collection + record_id` 为联合主键，`data` 为 JSON，`deleted` 为软删除墓碑，`seq` 为按用户递增的变更序号）。各集合的 `record_id` 规则见 `lib/services/cloud/cloud_adapters.dart` 顶部注释。

| collection | 本地来源 | record_id |
| --- | --- | --- |
| `notes` | Isar `Note` | 本地 id → 云端 uuid 映射（`cloud_map_notes`） |
| `marathons` | Isar `Marathon` | 本地 id → 云端 uuid 映射（`cloud_map_marathons`） |
| `race_extras` | GetStorage `race_extras` | 对应赛事的云端 uuid |
| `health_weights` / `health_exercises` / `health_diets` | GetStorage 同名 key | 日期 `yyyy-MM-dd` |
| `quotes` | GetStorage `quotes_list` | 语录 id |
| `kit_panels` | GetStorage `kit_panels` | 分类 id |
| `timetable` | GetStorage `timetable_v1` | 固定 `default`（整份课表） |
| `settings` | GetStorage 白名单 key：`userName`、`font_level`、`rulerScaleFactor`、`autoDarkMode`、`isDarkMode` | 设置 key |

---

## 2. 部署步骤（约 5 分钟）

前置：Node.js 18+（本地测试需 Node 22+）、Cloudflare 账号（免费版即可）、能访问 Cloudflare 的网络。

```bash
cd cloudflare
npx wrangler login            # 浏览器授权登录 Cloudflare
```

### 2.1 创建 D1 数据库

```bash
npx wrangler d1 create cabbbage-db
```

把输出里的 `database_id` 填进 `cloudflare/wrangler.toml`：

```toml
[[d1_databases]]
binding = "DB"
database_name = "cabbbage-db"
database_id = "这里粘贴你的 database_id"
```

### 2.2 导入表结构

```bash
# 远程库就是 Cloudflare 上的正式库（后面 Worker 用的就是它）
npx wrangler d1 execute cabbbage-db --remote --file=./schema.sql
```

> 也可以在 Cloudflare Dashboard → Storage & Databases → D1 → 选中库 → Console 里粘贴 `schema.sql` 执行。

### 2.3 设置 JWT 签名密钥

```bash
openssl rand -base64 32            # 生成随机密钥
npx wrangler secret put AUTH_SECRET # 粘贴上面的随机串（至少 16 位，建议 32 位以上）
```

> `AUTH_SECRET` 只在 Cloudflare 端保存，**不要**写进 `wrangler.toml`、不要提交到 Git。
> 换掉该密钥后，所有已签发 token 会立即失效（所有设备需要重新登录）。

### 2.4 部署 Worker

```bash
npx wrangler deploy
```

输出会给出访问地址，形如 `https://cabbbage-sync.<你的子域>.workers.dev`。

### 2.5 验证

```bash
BASE=https://cabbbage-sync.<你的子域>.workers.dev

curl $BASE/api/health
# {"ok":true,"time":...}

curl -X POST $BASE/api/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"email":"me@example.com","password":"secret123"}'
# {"token":"...","expiresAt":...,"user":{"id":"...","email":"me@example.com","createdAt":...}}

TOKEN=<上面返回的 token>
curl -X POST $BASE/api/sync \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"since":0,"changes":[{"collection":"notes","id":"demo-1","data":{"text":"hello"},"updatedAt":1700000000000}]}'
```

没有 token 访问 `/api/sync` 或 `/api/records` 应返回 `401`。

### 2.6 在 Flutter 端填地址

修改 `lib/services/cloud/cloud_config.dart`：

```dart
static const String baseUrl = 'https://cabbbage-sync.<你的子域>.workers.dev';
```

重新运行 App → 设置 → 云端同步 → 注册 / 登录。登录成功会自动把本机现有数据上传到该账号，其他设备登录同一账号即可拉取。

### 2.7 本地调试（可选）

```bash
cd cloudflare
cp .dev.vars.example .dev.vars       # 改里面的 AUTH_SECRET
npx wrangler d1 execute cabbbage-db --local --file=./schema.sql
npx wrangler dev                     # 默认 http://127.0.0.1:8787
```

Flutter 端调试时把 `baseUrl` 改成：Android 模拟器 `http://10.0.2.2:8787`、iOS 模拟器 / 桌面 `http://127.0.0.1:8787`、真机用电脑局域网 IP。
（Android 9+ 明文 HTTP 需在调试用 `AndroidManifest.xml` 临时允许 `usesCleartextTraffic`，正式环境务必使用 HTTPS。）

### 2.8 跑一遍 Worker 测试（可选）

```bash
cd cloudflare
node --test test/*.test.mjs
```

使用 Node 22 内置 `node:sqlite` 在内存里模拟 D1，覆盖：健康检查 / CORS、注册登录登出与 token 失效、多用户严格隔离、增量同步与 LWW 冲突、软删除墓碑、单条 CRUD 与参数校验、510 条记录分页拉取（共 6 组用例）。

---

## 3. 接口一览

| 方法 | 路径 | 鉴权 | 说明 |
| --- | --- | --- | --- |
| GET | `/api/health` | 否 | 健康检查 |
| POST | `/api/auth/register` | 否 | 注册 `{email, password}` → `{token, expiresAt, user}` |
| POST | `/api/auth/login` | 否 | 登录 `{email, password}` → `{token, expiresAt, user}` |
| POST | `/api/auth/logout` | 是 | 登出；`{all:true}` 会让该账号所有 token 立即失效 |
| GET | `/api/me` | 是 | 当前登录用户 |
| POST | `/api/sync` | 是 | 增量同步 `{since, changes[]}` → `{cursor, hasMore, changes[], conflicts[]}` |
| GET | `/api/records?collection=&since=&limit=&includeDeleted=` | 是 | 当前用户的记录列表 |
| GET | `/api/records/:collection/:id` | 是 | 单条查询 |
| PUT | `/api/records/:collection/:id` | 是 | 新增或修改 `{data, updatedAt?}` |
| DELETE | `/api/records/:collection/:id?updatedAt=` | 是 | 软删除（写墓碑） |

约定：

- 鉴权头：`Authorization: Bearer <token>`；token 为 HS256 JWT，30 天有效，payload 含 `sub`（用户 id）与 `tv`（token_version）。
- 错误统一为 `{"error":{"code":"...","message":"..."}}`，常见状态码：400 参数错误 / 401 未登录或 token 失效 / 404 不存在 / 409 邮箱已注册 / 413 数据过大。
- 冲突策略 **Last-Write-Wins**：每条记录带 `updatedAt`（毫秒），只有 `传入 updatedAt >= 库中 updatedAt` 才会覆盖；否则该条不生效，服务端在 `conflicts` 里返回当前版本，客户端以服务端为准。
- 同步游标 `cursor` 是服务端按用户分配的变更序号 `seq` 水位：客户端下次带 `since = cursor` 即可增量拉取；`hasMore = true` 时继续拉取下一页。
- 删除是软删除（`deleted = 1` 的墓碑记录），这样删除动作也能同步到其他设备；墓碑数据量很小，个人项目可长期保留。

---

## 4. Flutter 端接入说明

### 4.1 已完成的接入

- `lib/main.dart`：`Get.put(CloudAuthService(), permanent: true)`、`Get.put(CloudSyncService(), permanent: true)`；
- `lib/routes.dart`：新增 `/cloud` 路由（`CloudSyncPage`）；
- `lib/pages/settings_page.dart`：设置页新增「云端同步」入口；
- 各扩展 Controller（Health / Quote / Kit / Timetable / RaceExtra / FontScale）新增 `reload()`，供同步写回本地后刷新界面；
- `MyInputField` 增加 `obscureText` 参数（密码框用）。

不需要改任何 Isar 模型或 `.g.dart`。

### 4.2 登录 / 登出（`CloudAuthService`）

```dart
final auth = Get.find<CloudAuthService>();

// 注册（成功即自动登录，token 落盘 GetStorage）
await auth.register('me@example.com', 'secret123');

// 登录（App 重启后 onInit 会自动恢复，无需重复登录）
await auth.login('me@example.com', 'secret123');

// 登出：调用服务端登出接口 + 清理本地 token
await auth.logout();

// 状态：auth.loggedIn / auth.user
```

### 4.3 同步（`CloudSyncService`）

```dart
final sync = Get.find<CloudSyncService>();

await sync.onLoggedIn();      // 登录成功后调用：首次绑定上传本机数据，同账号续传
await sync.syncNow();         // 立即同步（手动按钮）
sync.notifyLocalChanged();    // 本地改动后调用（防抖 2 秒自动同步；不调用也会被 45 秒周期同步兜底）
await sync.setAutoSync(false); // 关闭自动同步
await sync.refreshPendingCount(); // 刷新「待同步条数」
```

行为要点：

- **本地优先**：所有页面仍然直接读写 Isar / GetStorage，断网不影响任何功能；
- **差分上传**：每个账号在本地保存「影子状态」（上次与云端一致的数据）和游标，同步时对比本地当前数据与影子得到增删改列表，分批（每批 ≤ 20 条）推送；
- **增量拉取**：服务端返回 `seq > cursor` 的变更（含自己推送的回声，客户端按影子状态幂等跳过），写回 Isar / GetStorage 并刷新对应 Controller；
- **离线自动恢复**：网络异常 / 5xx 时按 10s、30s、1m、3m、5m 退避重试；App 回到前台、每 45 秒也会自动同步；切到后台时原生网络恢复后回到前台即可继续；
- **登录态过期**：任一接口返回 401 时自动清理本地登录态并提示重新登录；
- **多账号防串号**：本机数据首次绑定账号后记录 `cloud_owner_uid`；若登录另一个账号，会弹窗确认「清空本机数据并以新账号云端为准」后才切换（清空后首轮只拉取不上传，避免把旧账号数据推到新账号）；
- **新设备 / 重装后登录已有账号**：首次绑定时会先探测云端——云端为空（全新账号）则把本机数据整体上传；云端已有数据则先拉取云端为准，其中「整份文档型」集合（清单 / 课表）以云端数据替换本机默认种子，本机首次进入写入的内置示例笔记 / 示例赛事（`lib/models/seed_data.dart`）也会先删除，不会与云端原件重复或被当成新记录再上传一份，其余本地数据（用户自己写的笔记 / 赛事 / 健康记录 / 设置等）随后正常上传合并；
- **冲突**：同一记录两端都改时，以 `updatedAt` 较新的一方为准，被覆盖的一方自动采纳服务端版本。

### 4.4 直接调用记录 CRUD（可选）

```dart
final api = Get.find<CloudAuthService>().api; // 已自动带上 token

await api.putRecord('notes', 'custom-id', {'text': 'hello'});
final one = await api.getRecord('notes', 'custom-id');
final list = await api.listRecords(collection: 'notes', since: 0, limit: 500);
await api.deleteRecord('notes', 'custom-id');
```

---

## 5. 免费套餐用量与限制

| 项目 | 免费额度 | 本方案消耗 |
| --- | --- | --- |
| Workers 请求 | 100,000 次 / 天 | 每次同步 1~N 次请求（日常个位数） |
| Workers CPU | 10 ms / 请求 | 零依赖纯 JS + 原生 WebCrypto；PBKDF2 迭代取 Workers 上限 100,000 |
| D1 行读 | 5,000,000 行 / 天 | 每次同步只读变更行 |
| D1 行写 | 100,000 行 / 天 | 只写有变化的记录 |
| D1 存储 | 5 GB | 纯文本 JSON，个人数据远小于该值 |
| D1 查询数 / Worker 调用 | 50 条（免费版） | 单批推送上限 20 条（最坏 2×20+2 条查询），留足余量 |

> 如果后续数据量很大，可以自行调大 `CloudConfig.maxPushPerRound` 与 Worker 的 `MAX_RECORDS_PER_PUSH`（需付费套餐才能超过 50 条查询/调用）。

---

## 6. 安全注意事项

**服务端**

- `AUTH_SECRET` 只通过 `wrangler secret put` 配置，长度 ≥ 16（建议 32 字节随机）；泄露后立即轮换（所有旧 token 立即失效）。
- 密码使用 PBKDF2-SHA256（100,000 次迭代，Workers 上限）+ 每用户 16 字节随机盐，数据库只存哈希；不存明文。
- 登录失败统一返回「邮箱或密码错误」，避免账号枚举；token 签名用定长比较。
- 所有业务接口先过 `authenticate()`；**用户 id 只取自 token 校验后的 `users` 记录，绝不从请求体 / 查询参数 / 路径里取 `user_id`**；所有 `records` / `user_seq` SQL 强制 `user_id = ?` 且绑定 token 用户 id；`records` 主键含 `user_id`，同 `record_id` 在不同用户下互不影响。
- 服务端对 `collection`、`record_id` 做正则白名单校验，对 `data` 只接受 JSON 对象，限制请求体 1MB、单条记录 256KB、单批 20 条。
- 响应带 `Cache-Control: no-store`；`AUTH_SECRET` 未配置时 fail closed（直接 500，不会用空密钥签发 token）。
- 登出为轻量无状态：默认只由客户端丢弃 token（token 到期前若被窃取仍可用，个人项目可接受）；调用 `/api/auth/logout` 传 `{"all":true}` 可递增 `token_version` 让该账号所有 token 立即失效。生产上如需强制吊销单个 token，可再加 `sessions` 表或缩短 `TOKEN_TTL_MS`。
- 使用 HTTPS（`*.workers.dev` 自带）；不要关闭 Worker 的 TLS。
- 可选加固：个人使用可在 Cloudflare Dashboard 给 Worker 加 WAF 限流规则 / Turnstile / Cloudflare Access；注册接口可临时在 Worker 里加一个 `INVITE_CODE` 校验，避免陌生人注册占用 D1 配额。
- 保护 Cloudflare 账号：开启两步验证；`wrangler login` 的 OAuth 凭证、`.dev.vars`、`node_modules` 都不要提交（`cloudflare/.gitignore` 已忽略）。
- 定期备份 D1：`npx wrangler d1 export cabbbage-db --remote --output=backup.sql`。

**客户端**

- token 存在 GetStorage（应用私有目录，未额外加密）；不要 root / 越狱设备上使用敏感数据；注销或换机前可在设置页退出登录。
- 切换账号会清空本机数据（已弹窗确认），防止把上一个账号的本地数据上传到新账号。
- 云端返回的数据写回本地时做了白名单限制：`settings` 只接受 5 个基础设置 key，不会覆盖 `cloud_token`、`uuid`、`isFirstRun` 等关键本地键。
- 不要在日志或截图中打印 token / 密码。

---

## 7. 已知取舍与限制

- **图片记录**（`Note.cabId = 8`）只同步文本（本地图片路径），不同步图片文件本身；换设备后图片无法直接显示。如需同步图片，可后续接入 Cloudflare R2（免费 10GB）。
- 设备相关配置（`uuid`、`version`、`buildNumber`、`isFirstRun`）不同步，避免多设备互相干扰。
- 没有邮箱验证码、找回密码、刷新 token 机制：密码忘记只能直接删改 D1 `users` 表重建账号（个人项目足够）。
- 冲突是记录级 Last-Write-Wins（同一记录两端同时改只保留较新一份；笔记正文以整条记录为单位）。
- 客户端使用 `dart:io`（与现有 `update_service.dart` 一致），因此仅支持 Android / iOS / 桌面端，不支持 Flutter Web。
- 本地存储为明文（与改造前一致）。
