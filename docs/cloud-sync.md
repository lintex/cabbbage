# Cabbbage 云端同步（Cloudflare Workers + D1 + R2）

> 目标：在**不引入任何付费服务**的前提下，为 App 增加用户注册 / 登录 / 登出与跨设备数据同步（含图片附件）；
> 本地数据仍可离线读写，网络恢复后自动同步；不同用户的数据在服务端严格按 `user_id` 隔离。

## 1. 方案总览

```text
Flutter App（本地优先）
 ├─ 本地数据：Isar（Note / Marathon）+ GetStorage（健康 / 清单 / 语录 / 课表 / 赛事扩展 / 设置）
 ├─ 图片笔记：Note.cabId = 8，本机 Note.text 是绝对路径，云端记录里只存 R2 文件名
 ├─ CloudAuthService：注册 / 登录 / 登出，token 持久化在 GetStorage（重启免登录）
 ├─ CloudSyncService：本地快照 ↔ 影子状态做差分 → 分批 POST /api/sync → 拉取远端变更写回本地
 │                    同步前后补齐图片附件（PUT/GET /api/files/:name）；网络失败按退避自动重试
 └─ CloudApi（dart:io HttpClient，无额外依赖）
              │  HTTPS + Authorization: Bearer <token>
              ▼
Cloudflare Worker（cloudflare/src/index.js，零依赖）
 ├─ /api/auth/*   注册、登录（PBKDF2-SHA256 + 盐）、登出
├─ /api/account/delete 注销账号（验证密码后删除全部记录与附件）
 ├─ /api/me       当前用户
 ├─ /api/sync     推送本地变更 + 拉取 since 之后的变更（LWW 冲突裁决）
 ├─ /api/records  记录 CRUD（列表 / 单条查 / 改 / 软删）
 └─ /api/files    图片附件上传 / 下载 / 检查 / 删除（R2 binding: env.BUCKET，key 固定 u/<userId>/<name>）
        │                                   │
        ▼                                   ▼
Cloudflare D1（SQLite）              Cloudflare R2（图片附件）

交付物位置：

| 内容 | 路径 |
| --- | --- |
| D1 建表 SQL | `cloudflare/schema.sql` |
| Worker 完整代码 | `cloudflare/src/index.js` |
| Worker 配置 / 依赖（含 R2 绑定） | `cloudflare/wrangler.toml`、`cloudflare/package.json`、`cloudflare/.dev.vars.example` |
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

图片附件：`Note.cabId = 8` 的图片笔记，`notes.data.text` 存 R2 文件名，文件本身存 R2 对象 `u/<userId>/<fileName>`（`PUT/GET/HEAD/DELETE /api/files/:name`）；同步机制见 4.4 节。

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

### 2.3 创建 R2 存储桶（图片附件）

```bash
npx wrangler r2 bucket create cabbbage-files
```

`cloudflare/wrangler.toml` 里已经写好绑定（桶名可改，但两边要一致）：

```toml
[[r2_buckets]]
binding = "BUCKET"
bucket_name = "cabbbage-files"
```

> 首次使用 R2 需要先在 Cloudflare Dashboard → R2 Object Storage 开通（Cloudflare 通常要求先绑定支付方式才能开通，免费额度内不产生费用，见第 5 节）。
> **不开通 R2 也能正常同步文字数据**：未绑定 `BUCKET` 时文件接口返回 `501 R2_NOT_CONFIGURED`，App 会自动降级为只同步图片记录的文字/文件名，并在同步页给出提示。
> 本地 `wrangler dev` 调试时会自动用本地模拟的 R2，不需要额外步骤。

### 2.4 设置 JWT 签名密钥

```bash
openssl rand -base64 32            # 生成随机密钥
npx wrangler secret put AUTH_SECRET # 粘贴上面的随机串（至少 16 位，建议 32 位以上）
```

> `AUTH_SECRET` 只在 Cloudflare 端保存，**不要**写进 `wrangler.toml`、不要提交到 Git。
> 换掉该密钥后，所有已签发 token 会立即失效（所有设备需要重新登录）。

### 2.5 部署 Worker

```bash
npx wrangler deploy
```

输出会给出访问地址，形如 `https://cabbbage-sync.<你的子域>.workers.dev`。

### 2.5.1 配置 AI 日记总结（可选，智谱 GLM Flash）

日记页顶部的「AI 总结」通过 Worker 的 `POST /api/ai/summary` 调用智谱免费模型 `glm-4-flash`（可用环境变量 `AI_MODEL` 改成 `glm-4.7-flash` 等）。

1. 到 [智谱开放平台](https://open.bigmodel.cn) 注册 / 登录，实名认证后创建 API Key；
2. 写入 Worker 密钥（不要写进 `wrangler.toml`）：

```bash
npx wrangler secret put ZHIPU_API_KEY   # 粘贴智谱 API Key
```

3. 重新部署生效（已部署过 Worker 只需这一步）：

```bash
npx wrangler deploy
```

App 端需登录云端同步后才能使用；总结按日期缓存在本机，内容变化后卡片会提示「内容有更新」，点刷新重新生成。 Worker 端限制单用户每小时 30 次、单次输入最多 6000 字。

### 2.6 验证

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

# 图片附件（R2）：上传 / 下载
curl -X PUT $BASE/api/files/demo.jpg \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: image/jpeg' \
  --data-binary @demo.jpg
curl $BASE/api/files/demo.jpg -H "Authorization: Bearer $TOKEN" -o out.jpg
```

没有 token 访问 `/api/sync`、`/api/records` 或 `/api/files/...` 应返回 `401`。

### 2.7 在 Flutter 端填地址

修改 `lib/services/cloud/cloud_config.dart`：

```dart
static const String baseUrl = 'https://cabbbage-sync.<你的子域>.workers.dev';
```

重新运行 App → 设置 → 云端同步 → 注册 / 登录。登录成功会自动把本机现有数据上传到该账号，其他设备登录同一账号即可拉取。

### 2.8 本地调试（可选）

```bash
cd cloudflare
cp .dev.vars.example .dev.vars       # 改里面的 AUTH_SECRET
npx wrangler d1 execute cabbbage-db --local --file=./schema.sql
npx wrangler dev                     # 默认 http://127.0.0.1:8787（R2 使用本地模拟存储）
```

Flutter 端调试时把 `baseUrl` 改成：Android 模拟器 `http://10.0.2.2:8787`、iOS 模拟器 / 桌面 `http://127.0.0.1:8787`、真机用电脑局域网 IP。
（Android 9+ 明文 HTTP 需在调试用 `AndroidManifest.xml` 临时允许 `usesCleartextTraffic`，正式环境务必使用 HTTPS。）

### 2.9 跑一遍 Worker 测试（可选）

```bash
cd cloudflare
node --test test/*.test.mjs
```

使用 Node 22 内置 `node:sqlite` 在内存里模拟 D1，覆盖：健康检查 / CORS、注册登录登出与 token 失效、多用户严格隔离、增量同步与 LWW 冲突、软删除墓碑、单条 CRUD 与参数校验、510 条记录分页拉取、R2 图片附件上传 / 下载 / HEAD / 删除 / 用户隔离与校验、R2 附件列表与分页（共 8 组用例）。

---

## 3. 接口一览

| 方法 | 路径 | 鉴权 | 说明 |
| --- | --- | --- | --- |
| GET | `/api/health` | 否 | 健康检查 |
| POST | `/api/auth/register` | 否 | 注册 `{email, password}` → `{token, expiresAt, user}` |
| POST | `/api/auth/login` | 否 | 登录 `{email, password}` → `{token, expiresAt, user}` |
| POST | `/api/auth/logout` | 是 | 登出；`{all:true}` 会让该账号所有 token 立即失效 |
| POST | `/api/account/delete` | 是 | 注销账号 `{password}`：校验密码后删除全部记录、R2 附件与账号本身（不可恢复） |
| GET | `/api/me` | 是 | 当前登录用户 |
| POST | `/api/sync` | 是 | 增量同步 `{since, changes[]}` → `{cursor, hasMore, changes[], conflicts[]}` |
| GET | `/api/records?collection=&since=&limit=&includeDeleted=` | 是 | 当前用户的记录列表 |
| GET | `/api/records/:collection/:id` | 是 | 单条查询 |
| PUT | `/api/records/:collection/:id` | 是 | 新增或修改 `{data, updatedAt?}` |
| DELETE | `/api/records/:collection/:id?updatedAt=` | 是 | 软删除（写墓碑） |
| GET | `/api/files?limit=&cursor=` | 是 | 列出当前账号自己的图片附件 `{files:[{name,size,uploaded}], hasMore, nextCursor}` |
| PUT | `/api/files/:name` | 是 | 上传图片附件：原始二进制 body，`Content-Type` 仅限 jpeg/png/gif/webp/bmp/heic/heif，≤ 10MB，每账号总量 ≤ 500MB → `{ok,name,size,contentType}` |
| GET | `/api/files/:name` | 是 | 下载图片附件（返回二进制） |
| HEAD | `/api/files/:name` | 是 | 检查附件是否存在（`Content-Length` / `Content-Type`） |
| DELETE | `/api/files/:name` | 是 | 删除图片附件 |
| POST | `/api/ai/summary` | 是 | AI 日记总结 `{date, content}` → `{summary, model}`；服务端用 `ZHIPU_API_KEY` 调智谱 GLM Flash，单用户每小时 30 次、输入最多 6000 字 |

约定：

- 鉴权头：`Authorization: Bearer <token>`；token 为 HS256 JWT，30 天有效，payload 含 `sub`（用户 id）与 `tv`（token_version）。
- 注册密码至少 8 位（已有账号的旧密码仍可登录）；登录失败、注册、注销均有限流：登录同 IP+邮箱 10 分钟最多失败 10 次，注册同 IP 每小时最多 20 次，注销同账号 10 分钟最多失败 5 次（单 isolate 内存计数，超出返回 429）。
- 错误统一为 `{"error":{"code":"...","message":"..."}}`，常见状态码：400 参数错误 / 401 未登录或 token 失效 / 404 不存在 / 409 邮箱已注册 / 413 数据或文件过大 / 415 非图片类型 / 501 服务端未绑定 R2（`R2_NOT_CONFIGURED`）。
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
- **新设备 / 重装后登录已有账号**：首次绑定时会先探测云端——云端为空（全新账号）则把本机数据整体上传；云端已有数据则先拉取云端为准，其中「整份文档型」集合（语录 / 清单 / 课表）以云端数据替换本机默认种子，不会把默认种子重复上传，其余集合（笔记 / 赛事 / 健康记录 / 设置等）的本机数据随后正常上传合并；
- **冲突**：同一记录两端都改时，以 `updatedAt` 较新的一方为准，被覆盖的一方自动采纳服务端版本。

### 4.4 图片附件同步（Cloudflare R2）

图片笔记在本地是 `Note.cabId = 8`，`Note.text` 是本机绝对路径（`<应用文档目录>/note_images/<时间戳>_<序号>.<扩展名>`）。

同步时的处理：

- **云端记录**：`notes` 记录里的 `text` 保存的是 R2 文件名（如 `1723456789_1.jpg`），不是本机绝对路径——这样不同设备同一份数据的差分结果一致，不会因路径不同反复触发「修改」；非常规文件名会确定性地清洗成合法文件名。
- **上传**：每次同步在推送记录前，扫描本地图片笔记，凡本地文件存在且尚未确认上传的，调用 `PUT /api/files/:name` 上传到 R2（`Content-Type` 按扩展名推断，单张 ≤ 10MB）。上传成功后记入本地 `cloud_uploaded_images`，不会重复上传。
- **下载**：拉取到新的 / 变更的图片记录时，写回本地前若 `note_images/<name>` 不存在，会自动 `GET /api/files/:name` 下载并落盘，再把 `Note.text` 设为该本地路径；同步结束前还会再扫一遍本机缺失的图片文件补齐（覆盖之前下载失败的情况）。若云端也没有该文件（404），则保留占位路径，笔记详情页会显示「图片文件不存在或已被清理」。
- **删除**：图片笔记删除被服务端接受后，会顺手调用 `DELETE /api/files/:name` 清理 R2 附件（失败忽略，最多留下一个孤儿文件）。冲突被拒绝的删除不会删附件。
- **降级**：服务端未绑定 R2（`501 R2_NOT_CONFIGURED`）时，App 自动跳过附件上传/下载，只同步图片记录的文字/文件名，并在同步页「附件提示」中说明，不影响其它数据同步。
- **网络失败**：上传/下载过程中的网络异常会按退避时间重试；下载中断不会留下半截文件（写盘为一次性写入）。
- **清理孤儿附件**：同步页提供「清理云端孤儿图片」按钮（手动确认后执行）：先同步一次确保本机已拉全图片笔记，再用 `GET /api/files` 列出自己 R2 前缀下的所有文件，删除「未被任何图片笔记引用、且上传超过 24 小时」的文件；上传时间未知的文件不删；本机图片不受影响；未绑定 R2 时只提示不报错。

### 4.5 直接调用记录 CRUD（可选）

```dart
final api = Get.find<CloudAuthService>().api; // 已自动带上 token

await api.putRecord('notes', 'custom-id', {'text': 'hello'});
final one = await api.getRecord('notes', 'custom-id');
final list = await api.listRecords(collection: 'notes', since: 0, limit: 500);
await api.deleteRecord('notes', 'custom-id');

// 图片附件（同样自动带 token）
await api.uploadFile('demo.jpg', bytes, contentType: 'image/jpeg');
final data = await api.downloadFile('demo.jpg'); // 404 时返回 null
final list = await api.listFiles(); // 当前账号自己的附件列表（分页）
await api.deleteFile('demo.jpg');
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
| R2 存储 | 10 GB·月 | 图片附件（单张 ≤ 10MB，个人笔记图片远小于该值） |
| R2 Class A 操作（写 / 删） | 100 万次 / 月 | 只在新增或删除图片时产生 |
| R2 Class B 操作（读） | 1000 万次 / 月 | 只在同步下载图片时产生 |
| R2 流量（出站） | 免费、不限量 | 下载附件不计费 |

> 如果后续数据量很大，可以自行调大 `CloudConfig.maxPushPerRound` 与 Worker 的 `MAX_RECORDS_PER_PUSH`（需付费套餐才能超过 50 条查询/调用）。

---

## 6. 安全注意事项

**服务端**

- `AUTH_SECRET` 只通过 `wrangler secret put` 配置，长度 ≥ 16（建议 32 字节随机）；泄露后立即轮换（所有旧 token 立即失效）。
- 密码使用 PBKDF2-SHA256（100,000 次迭代，Workers 上限）+ 每用户 16 字节随机盐，数据库只存哈希；不存明文。
- 登录失败统一返回「邮箱或密码错误」，避免账号枚举；token 签名用定长比较。
- 所有业务接口先过 `authenticate()`；**用户 id 只取自 token 校验后的 `users` 记录，绝不从请求体 / 查询参数 / 路径里取 `user_id`**；所有 `records` / `user_seq` SQL 强制 `user_id = ?` 且绑定 token 用户 id；`records` 主键含 `user_id`，同 `record_id` 在不同用户下互不影响。
- 服务端对 `collection`、`record_id` 做正则白名单校验，对 `data` 只接受 JSON 对象，限制请求体 1MB、单条记录 256KB、单批 20 条。
- 图片附件只接受 `image/*`（否则 415）、单文件 ≤ 10MB（413）、文件名只允许 `[A-Za-z0-9._-]` 且以字母数字开头、≤ 128 字符，并拒绝含 `..` / `/` 的名字；R2 对象 key 固定为 `u/<token 用户 id>/<name>`，**用户 id 只来自 token**，无法读写别人的前缀；获取 / 删除不存在的附件不影响安全（只会返回 404 或幂等成功）。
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

- **图片附件**通过 Cloudflare R2 同步（每张 ≤ 10MB，仅 `image/*`；超限或非图片格式会在同步页提示并跳过该张）。云端未开通 R2 时自动降级为只同步文件名、不同步图片文件。删除笔记时若离线或附件删除失败，可能在 R2 留下孤儿文件，可在同步页「清理云端孤儿图片」或 Cloudflare Dashboard 的 R2 桶中手动清理。
- 设备相关配置（`uuid`、`version`、`buildNumber`、`isFirstRun`）不同步，避免多设备互相干扰。
- 没有邮箱验证码、找回密码、刷新 token 机制：密码忘记只能直接删改 D1 `users` 表重建账号（个人项目足够）。
- 冲突是记录级 Last-Write-Wins（同一记录两端同时改只保留较新一份；笔记正文以整条记录为单位）。
- 客户端使用 `dart:io`（与现有 `update_service.dart` 一致），因此仅支持 Android / iOS / 桌面端，不支持 Flutter Web。
- 本地存储为明文（与改造前一致）。
