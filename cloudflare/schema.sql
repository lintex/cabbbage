-- ============================================================
-- Cabbbage 云同步 · Cloudflare D1 建表 SQL（SQLite 方言）
--
-- 使用方式（任选其一）：
--   1) 远程库：npx wrangler d1 execute cabbbage-db --remote --file=./schema.sql
--   2) 本地库：npx wrangler d1 execute cabbbage-db --local  --file=./schema.sql
--   3) 或登录 Cloudflare Dashboard → Storage & Databases → D1 → 选中库 → Console 粘贴执行
--
-- 设计要点：
--   * 所有业务数据都放在 records 表，并以 (user_id, collection, record_id) 为联合主键；
--     user_id 永远由 Worker 从登录 token 中解析后写入，绝不接受客户端传入。
--   * records.seq 是「按用户递增」的变更序号，用于增量同步（客户端只拉取 seq > cursor 的记录）。
--   * 删除采用软删除（deleted = 1 的墓碑记录），保证删除动作也能同步到其他设备。
--   * 账号密码只保存 PBKDF2-SHA256 哈希 + 随机盐，不保存明文。
-- ============================================================

-- 用户表
CREATE TABLE IF NOT EXISTS users (
  id              TEXT    PRIMARY KEY,              -- UUID
  email           TEXT    NOT NULL UNIQUE,           -- 统一转小写去空格后存储
  password_hash   TEXT    NOT NULL,                  -- PBKDF2-SHA256 哈希（hex）
  password_salt   TEXT    NOT NULL,                  -- 每用户独立随机盐（hex）
  iterations      INTEGER NOT NULL DEFAULT 100000,   -- PBKDF2 迭代次数（Workers WebCrypto 上限 100000）
  token_version   INTEGER NOT NULL DEFAULT 0,        -- 递增后可使该用户此前签发的全部 token 失效
  created_at      INTEGER NOT NULL                   -- 毫秒时间戳
);

-- 每个用户的变更序号计数器（一次批量推送整体 +N，保证每条记录拿到唯一递增 seq）
CREATE TABLE IF NOT EXISTS user_seq (
  user_id TEXT    PRIMARY KEY,
  seq     INTEGER NOT NULL DEFAULT 0
);

-- 同步记录表：所有实体（笔记 / 赛事 / 健康记录 / 语录 / 清单 / 课表 / 设置…）统一存这里
CREATE TABLE IF NOT EXISTS records (
  user_id     TEXT    NOT NULL,               -- 归属用户（强制过滤字段）
  collection  TEXT    NOT NULL,               -- 集合名，如 notes / marathons / health_weights ...
  record_id   TEXT    NOT NULL,               -- 记录 id（Isar 记录用本地映射 uuid；按日期/业务主键的集合直接用主键）
  data        TEXT    NOT NULL,               -- JSON 字符串（软删除时为 '{}'）
  updated_at  INTEGER NOT NULL,               -- 客户端最后修改时间（毫秒），用于 Last-Write-Wins 冲突裁决
  deleted     INTEGER NOT NULL DEFAULT 0,     -- 0 正常 / 1 已删除（墓碑）
  seq         INTEGER NOT NULL,               -- 服务端分配的变更序号（按 user_id 递增）
  PRIMARY KEY (user_id, collection, record_id)
);

-- 增量拉取：WHERE user_id = ? AND seq > ? ORDER BY seq
CREATE INDEX IF NOT EXISTS idx_records_user_seq
  ON records (user_id, seq);

-- 按集合筛选 / 全量列出：WHERE user_id = ? AND collection = ? ...
CREATE INDEX IF NOT EXISTS idx_records_user_collection_seq
  ON records (user_id, collection, seq);
