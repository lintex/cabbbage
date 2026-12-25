# Cabbbage · 开笔记

![开笔记](https://img.shields.io/badge/Cabbbage-%E5%BC%80%E7%AC%94%E8%AE%B0-green)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%3E%3D3.2.2-0175C2?logo=dart&logoColor=white)
![License](https://img.shields.io/badge/License-未声明-lightgrey)

> 一个用 Flutter 写的「又卷又菜」的个人效率 + 跑步助手 App：**笔记 · 待办 · 日记 · 健康记录（体重/锻炼/饮食） · 比赛助手 · 配速工具 · 田协等级 · 参赛清单 · 课程表 · 尺子**，一个都不少。

项目主页：<https://github.com/lintex/cabbbage>

---

## 目录

- [项目简介](#项目简介)
- [功能清单](#功能清单)
- [技术栈](#技术栈)
- [目录结构](#目录结构)
- [架构与关键约定](#架构与关键约定)
- [快速开始](#快速开始)
- [开发指南（频繁改代码先看这里）](#开发指南频繁改代码先看这里)
- [版本发布清单](#版本发布清单)
- [常见问题](#常见问题)
- [已知遗留与待办](#已知遗留与待办)

---

## 项目简介

**Cabbbage（开笔记）** 是一款跨平台（主要面向 Android / iOS）的本地优先效率 & 跑步工具。所有数据都保存在设备本地，无需登录、无需联网即可使用；**另可选登录账号，把数据同步到自己的 Cloudflare D1（Workers + D1，免费套餐即可，见 [docs/cloud-sync.md](docs/cloud-sync.md)）实现多设备同步**：

- 结构化数据（笔记、待办、马拉松赛事）用 **Isar 3** 数据库；
- 扩展功能（健康记录、参赛清单、可编辑课表、赛事扩展字段、字体档位等）用 **GetStorage 存 JSON**，不需要重新生成 Isar 代码；
- 轻量配置（主题、昵称、UUID）也存 `GetStorage`；版本号统一从安装包 `PackageInfo` 读取，不手动存储/填写；
- 云端同步（可选）：Cloudflare Worker + D1 提供注册 / 登录 / 登出与增量同步接口，按 `user_id` 严格隔离；本地读写不依赖网络，断网照常使用，网络恢复后自动同步。

- 当前版本：`26.1225.2250`（`pubspec.yaml` 写作 `26.12.25+26122523`，构建时用 `--build-name=26.1225.2250 --build-number=26122523`）
- 版本规则：统一使用「两位年份.月日.时分」三段式，如 `26.1223.1958`（月日四位、24 小时制两位时分）；Android `versionCode` 取 `YYMMDDHH`（如 `26122319`，不超过 2100000000）
- 状态管理：**GetX**（路由、依赖注入、响应式）
- 融合自「小西跑步助手」微信小程序（XiaoxiTools）的全部实用功能，并修复了原 cabbbage 的多处缺陷

---

## 功能清单

| 模块 | 入口路由 | 说明 |
| --- | --- | --- |
| 仪表盘 | `/dashboard` | 首页：赛事倒计时列表、**健康记录概览**（最新体重 / 今日锻炼 / 今日饮食）、快捷输入（相册图片 / 新建待办 / 剪贴板一键记录 / 新建笔记，位于待办上方）、最近待办（可直接新建）、**随机笔记方块**（单个方块不滚动，从全部笔记中随机展示 3 条，点击进入笔记页，返回后重新随机）；已移除底部「卷·Logo·菜」页脚；**各页面滚动内容末尾**统一显示一条随机笔记（`MyQuoteFooter`，随页面滚动、不再吸底；**只取笔记第一行/第一句话，超过 20 个字自动截断加省略号**，不加引号，使用默认字体，切换页面时重随；尺子页除外） |
| 桌面小组件（Android） | 系统桌面 | 按仪表盘卡片还原的三个 AppWidget，可单独添加、自由调整大小：**马拉松比赛助手**（最近 3 场赛事倒计时，4×2）、**待办事项**（最近 3 条待办 + 右上角「＋」直接新增，4×2）、**随机笔记**（随机 3 条笔记，4×3）；日间/夜间配色跟随系统，点击进入对应页面（`/marathon`、`/todo`、`/note`、`/todo?add=1`） |
| 日记时间线 | `/timeline` | 顶部日期选择条（最近 14 天 + 日历按钮任选历史日期，圆点标记有记录的日期）；点选日期后按创建时间升序展示当天全部记录（含草稿），显示时间轴与时刻；底部输入框发送后生成草稿（`cabId = 10`），历史日期下补记自动归入所选日期，单击进入编辑 |
| 笔记 | `/note` | 笔记列表（置顶优先、创建时间倒序，最多 50 条，含图片记录）。**单击直接进入编辑**；右下角红心默认不显示，仅标记「喜欢」后显示；长按分享/复制/删除（图片笔记不显示分享）；右上角三点菜单支持 置顶 / 标记喜欢（取消喜欢）/ 分享 |
| 笔记新建 / 编辑 | `/newNote`、`/editNote` | 重新设计：两页共用紫色主题编辑器卡片 + 底部固定格式工具栏；**所见即所得富文本编辑**：标题（`## `）、加粗（`**`）、引用（`> `）、行内代码（`` ` ``）在编辑区内直接渲染样式并隐藏标记符号，无需预览；工具栏统一 Material Rounded 图标（标题 / 加粗 / 引用 / 代码 / 粘贴），顶部统一圆角图标与「保存」胶囊按钮；编辑页 **300ms 防抖自动保存** + 保存中/已保存状态提示、字数统计（不计标记与空白），菜单支持 置顶 / 标记喜欢（取消喜欢）/ 分享 / 复制 / 保存 / 删除 / **笔记↔待办↔草稿 互转**，离开页面兜底落盘；新建保存前校验非空；图片笔记直接显示图片（旧的 `/noteDetail` 详情页已移除） |
| 笔记分享 | `/shareNote` | 以当前笔记文字生成图片卡片：6 套模板（晴空便签 / 素笺 / 墨绿 / 日落 / 星夜 / 手帐），顶部大预览 + 横向模板缩略带选中框，导出 1080×1440 PNG 并通过 `gal` 保存到系统相册「开笔记」（Android 10 及以下申请存储写入权限，iOS 申请相册写入权限）；自动拆分首行标题与正文，正文按字数自适应字号；图片笔记（`cabId = 8`）无文字内容不支持分享 |
| 待办 | `/todo` | 勾选切换完成、点击编辑、左滑删除（二次确认）、未完成优先排序；**待办内容超过一行自动换行完整显示**（不限制行数、不使用省略号截断，保留换行，勾选框与编辑按钮顶部对齐）；右下角浮动按钮新增 |
| 健康记录 | `/health` | 顶部渐变概览卡（最新体重 / 今日锻炼 / 今日饮食，点击切 Tab）+ 胶囊分段 Tab：**体重**（当日记录卡大号数值 ±0.1 斤步进、强调色滑块松手即存、较上次差值；近 30 天趋势三统计与曲线；历史列表带周几/相对日/增减/删除）；**锻炼**（力量 4 项 + 有氧 2 项卡片式输入与备注；趋势可切换力量/有氧并含均值线；历史按彩色指标 chip 展示，点击回填）；**饮食**（三餐图标卡 + 饱腹标签 + 大号分值滑块、备注；三餐均值趋势；历史列表点击回填）；支持补录前 3 天、删除二次确认、浅/深色主题与空状态。每天一条，按日期覆盖 |
| 马拉松比赛助手 | `/marathon` | 重新设计：顶部**列表 / 日历**胶囊切换 +「添加比赛」按钮；列表页含**下一场比赛**渐变概览卡、三组折叠（已确定 / 未确定 / 已过期）；**11 种比赛状态**（未开始/已中签/执裁/待抽签/已完赛/报名中/候补中签/未报名/未中签/弃赛/退赛）；赛事卡片展示状态/类型胶囊、时间地点与倒计时，**卡片上不再放删除按钮（避免误触）**，点击卡片进入赛事详情页；抽签倒计时提示仅在「待抽签」状态展示；月历视图进入时自动滚动定位到当月（全部月份一次性构建，当月卡片靠下也能定位），点击赛事进详情、点击周日空档按该日期新建 |
| 比赛新建 / 编辑 | `/raceEdit` | 全字段表单：赛事名称、比赛时间（日期+时间）、比赛类型（马拉松/半程马拉松/越野赛/健康跑/其他）、比赛状态、抽签日期/时间、起点、终点、酒店、领物点、参赛号 |
| 赛事详情 | `/raceDetail` | 点击赛事卡片进入：顶部渐变总览卡（状态/类型胶囊、赛事名、比赛时间、大号倒计时，有待抽签信息时并列显示抽签时间与倒计时）；分卡展示**赛事信息**（比赛时间/类型/状态/抽签时间）、**起终点**（起点/终点）、**参赛安排**（酒店/领物点/参赛号）；底部提供**编辑赛事**主按钮与**删除**描边按钮（二次确认后删除并返回列表）；赛事不存在时给出容错提示 |
| 配速工具 | `/pace` | 两个 Tab：**配速计算**（全马/半马/10公里/5公里/自定义距离；完赛时间 ↔ 配速 ↔ 时速三向联动；4:00/3:30/3:00/2:30 快捷目标）；**配速员分段**（全马/半马、完赛时间、起跑时间 → 平均配速 + 每公里累计用时 + 预计到达时刻，5km 加粗、终点行高亮） |
| 田协等级 | `/rank` | 内置中国田协大众选手等级标准（马拉松/半程马拉松/10公里/5公里 × 男/女 × 8 个年龄组）；输入年龄与完赛时间给出 精英级 / 一级 / 二级 / 未达标 及三档标准线 |
| 参赛清单 | `/checklist` | 重新设计：顶部**渐变进度概览卡**（进度环 + 已准备/总数 + 待准备提示 + 全部取消/恢复默认）；分类清单工具条支持 **全部展开 / 全部收起**；**拖动排序**取代上下箭头——长按分类标题或物品即可拖动（分类左侧常驻拖动手柄，编辑模式物品右侧也显示拖动手柄），支持分类排序、分类内物品排序、**跨分类拖动物品**（可插入任意位置、拖到分类标题放到最前、悬停 0.5 秒自动展开收起的目标分类、拖到上下边缘自动滚动），绿色插入指示线 + 实时落点高亮 + 跟手浮层卡片，松手后自动展开目标分类并高亮新位置；勾选已准备、新增/编辑/删除（删除二次确认）、全部取消勾选、恢复默认；编辑模式开关（显示修改/删除/拖动手柄，不再有上下箭头）；底部保留随机语录 |
| 课程表 | `/timeTable` | **可编辑**周课表：顶部概览条点击打开**课表设置**，可设置每天课节数（1–14 节）与每周显示星期（周一~周日任意勾选、至少保留一天，隐藏星期/减少节次的课程仍保留）；默认 8 节，第 1–4 节为上午、第 5 节起为下午，**第 4、5 节之间插入一条窄「午休」合并行**；**今天所在列整列淡绿高亮、当前时间所在节次整行淡橙高亮**（交叉叠加，每分钟自动刷新）；点击左侧节次打开时间面板：调整上课时间后下课时间默认 +45 分钟，同一上午/下午内后续课节按 10 分钟课间自动顺延（保留各自课时长度），并校验不与上一节/下午第一节重叠；点击格子编辑班级/老师/地点（可清空）；数据自动持久化，已移除表格下方说明文字 |
| 尺子 | `/ruler` | 按屏幕**真实物理 DPI** 换算的 `cm` / `inch` 双刻度尺（`CustomPainter` 绘制）；右下角校准按钮可对照真实尺子微调（倍率存 `rulerScaleFactor`） |
| 设置 | `/settings` | 昵称修改、UUID 复制、**云端同步入口**、**自动切换黑夜模式（真正跟随系统）**、手动黑夜模式、**字体三档（小 0.88× / 中 1.00× / 大 1.16×，全局生效）**、**桌面小组件（添加说明 / 立即刷新）**、**导出全部数据为 Markdown（可选保存文件夹，各分类一个 .md）**、系统管理、关于 |
| 云端同步 | `/cloud` | 注册 / 登录 / 登出（登录态本地持久化，重启免登录）；展示同步状态、待同步条数、上次同步时间；手动「立即同步」、自动同步开关；账号冲突时按记录最后修改时间 LWW 合并；换账号需确认清空本机数据。服务端代码在 `cloudflare/`，部署见 `docs/cloud-sync.md` |
| 关于 | `/about` | 版本号、检查更新（并行请求 GitHub API 与 Releases Atom 订阅源读取最新版本和更新说明，API 被限流/超时也能显示更新内容，下载中显示进度/支持取消，自动处理「安装未知应用」授权）、版权信息；**连点 logo 7 次** 可进入隐藏的 `/manage` 管理页（只读显示当前版本） |
| 全部功能 | `/grid` | 功能宫格聚合入口（记录与效率 / 跑步工具 两组） |
| 欢迎页 | `/welcome` | 首次运行 / 新构建号首次启动时展示，写入默认配置与示例数据（仅当本地无赛事/无笔记时） |
| 404 | `/notFound` | 未知路由兜底 |

其他细节：

- **主题**：日间 / 夜间双主题（`lib/theme/theme.dart`）；设置页可选「跟随系统」或手动切换，通过 `themeMode` 生效。
- **字体**：全部使用系统默认字体（已移除内置自定义字体，安装包体积由约 44MB 降到约 28MB）；设置页字体档位通过 `MediaQuery.textScaler` 全局缩放。
- **安装包 ABI**：Android 只保留 `arm64-v8a` 单架构（`android/app/build.gradle` 的 `defaultConfig.ndk.abiFilters` 已固定为 `arm64-v8a`，构建命令同时带 `--target-platform android-arm64` 让 Flutter 只生成 arm64 引擎），去掉了仅模拟器用的 `x86`/`x86_64` 和老的 32 位 `armeabi-v7a`，安装包体积约 28MB → 约 10MB；2019 年后的真机均为 arm64，覆盖绝大多数设备。
- **图片**：仪表盘的图片快捷按钮调用 `image_picker` 选图，复制到应用文档目录 `note_images/` 后以 `cabId = 8` 存入 `Note.text`，笔记页可查看。
- **反馈**：抽屉里的「反馈」使用 `feedback` 截图并通过系统邮件发送给 `cabbbage@qq.com`（需设备已配置邮件客户端）。
- **不迁移的内容**：原小程序的微信登录 / 知晓云云同步依赖小程序端账号与 BaaS 未移植；云同步改为可选的 Cloudflare Workers + D1 方案（`cloudflare/` + `docs/cloud-sync.md`），不登录时 App 仍为纯本地，另提供设置页「导出全部数据（Markdown）」备份方案。小程序 `plan` 页面原为占位页，未迁移。

---

## 技术栈

| 分类 | 选型 | 备注 |
| --- | --- | --- |
| 框架 | Flutter（SDK `>=3.2.2 <4.0.0`） | 支持 android / ios / web / windows / macos / linux 平台目录，主力移动端 |
| 状态管理 | `get: ^4.6.6` | 路由、依赖注入、`Obx` / `GetBuilder` |
| 本地数据库 | `isar: ^3.1.0+1` | 仅 `Note`、`Marathon` 两张表；配合 `isar_generator`、`build_runner` 生成 `.g.dart` |
| 键值 / JSON 存储 | `get_storage: ^2.1.1` | 配置、以及新增模块的本地 JSON 数据 |
| 图表 | 自绘 `MyLineChart`（`CustomPainter`）、`fl_chart`、`percent_indicator` | 体重/锻炼/饮食曲线、首页柱状图、环形进度 |
| 交互组件 | `flutter_slidable`、`badges`、`readmore`、`vibration`、`clipboard` | 滑动操作、徽标、展开全文、震动、剪贴板 |
| 系统能力 | `path_provider`、`package_info_plus`、`image_picker`、`flutter_email_sender`、`feedback`、`uuid`、`gal: ^2.3.3` | 路径、版本、选图、邮件反馈、分享图片保存相册（`gal` 在 Android 用 MediaStore，Android 10 及以下需 `WRITE_EXTERNAL_STORAGE` + `requestLegacyExternalStorage`） |
| 国际化 | `flutter_localizations` + 自定义 `Messages` | 默认 `zh_CN`，回退 `en_US` |
| 云端同步（可选） | Cloudflare Workers + D1 | Worker 零第三方依赖（`cloudflare/src/index.js`），PBKDF2-SHA256 密码哈希、HS256 JWT（30 天）、增量同步 / LWW 冲突 / 软删除；Flutter 端用 `dart:io HttpClient`，不新增依赖；免费套餐即可 |
| 代码规范 | `flutter_lints: ^4.0.0` | 配置见 `analysis_options.yaml` |

---

## 目录结构

```text
cabbbage/
├── lib/
│   ├── main.dart                    # 入口：错误页、Isar/GetStorage 初始化、注册全局 Controller、主题模式与字体缩放、路由
│   ├── routes.dart                  # GetX 路由表 Routes.pages + 依赖注入 ControllerBind
│   ├── messages.dart                # 国际化文案
│   ├── controllers/
│   │   ├── settings_controller.dart # 昵称等全局响应式状态
│   │   ├── health_controller.dart   # 体重/锻炼/饮食本地 JSON 存储与 CRUD
│   │   ├── kit_controller.dart      # 参赛清单
│   │   ├── timetable_controller.dart# 可编辑课程表
│   │   ├── race_extra_controller.dart # 赛事扩展字段（状态/类型/抽签）
│   │   └── font_scale_controller.dart # 全局字体档位
│   ├── models/
│   │   ├── database.dart            # Isar 封装 + 响应式列表 + 全部 CRUD（Note / Marathon）
│   │   ├── note.dart / note.g.dart  # 笔记/待办模型（Isar collection，.g.dart 为生成文件）
│   │   ├── marathon.dart / marathon.g.dart  # 马拉松赛事模型
│   │   ├── health_models.dart       # WeightRecord / ExerciseRecord / DietRecord
│   │   ├── kit_data.dart            # 参赛清单模型 + 默认 6 类 65 项种子
│   │   ├── timetable_models.dart    # 课表模型
│   │   ├── race_extra.dart          # RaceExtra + 11 种状态 / 类型常量与映射函数
│   │   ├── rank_standard.dart       # 田协大众等级标准数据与评定（纯 Dart）
│   │   └── weather_model.dart       # 天气 JSON 模型（暂未接入页面）
│   ├── pages/
│   │   ├── dashboard_page.dart      # 首页（赛事 / 健康概览 / 快捷输入 / 待办 / 随机笔记方块）
│   │   ├── welcome_page.dart        # 首次运行欢迎页 & 示例数据初始化
│   │   ├── note_page.dart           # 笔记列表
│   │   ├── notePage/                # 笔记新建/编辑/所见即所得编辑器 note_editor.dart/分享页（share_note_page.dart + note_share_templates.dart 6 套分享模板与绘制）
│   │   ├── todo_page.dart           # 待办
│   │   ├── timeline_page.dart       # 日记时间线
│   │   ├── health_page.dart         # 健康记录（3 Tab）
│   │   ├── healthPage/              # weight_tab / exercise_tab / diet_tab / health_style（共享视觉组件）
│   │   ├── race_assistant_page.dart # 比赛助手（下一场概览 + 列表 + 月历）
│   │   ├── raceAssistantPage/       # race_detail_page（赛事详情）/ race_style（共享视觉组件）
│   │   ├── raceEditPage/race_edit_page.dart # 赛事新建/编辑表单
│   │   ├── pace_calculate_page.dart # 配速工具（计算器 + 配速员分段）
│   │   ├── rank_page.dart           # 田协大众等级标准
│   │   ├── checklist_page.dart      # 参赛清单（拖动排序 / 跨分类移动 / 进度概览）
│   │   ├── checklistPage/           # checklist_style（共享配色、进度胶囊、拖动浮层卡片）
│   │   ├── timetable_page.dart      # 可编辑课程表（时段表格 / 今日列与当前节次高亮 / 午休行）
│   │   ├── timetablePage/           # timetable_style（配色/单元格底色）、timetable_settings_sheet（课节数/显示星期）、period_time_sheet（时间编辑与顺延提示）
│   │   ├── ruler_page.dart          # 尺子
│   │   ├── rulerPage/               # display_metrics.dart（读取真实 DPI）
│   │   ├── grid_page.dart           # 全部功能宫格
│   │   ├── settings_page.dart       # 设置页
│   │   ├── manage_page.dart         # 隐藏管理页（只读显示安装包当前版本）
│   │   ├── about_page.dart          # 关于 / 检查更新
│   │   ├── cloud_sync_page.dart     # 云端同步页（登录/注册/登出、同步状态与手动同步）
│   │   └── unknown_route_page.dart  # 404
│   ├── services/
│   │   ├── widget_bridge.dart       # 桌面小组件桥接：仪表盘数据快照推送 + 小组件点击路由跳转
│   │   ├── update_service.dart      # 检查更新：GitHub Releases 查询/版本比较/APK 下载/调起安装
│   │   └── cloud/                   # 云端同步接入层
│   │       ├── cloud_config.dart      # Worker 地址 baseUrl、超时、集合名（部署后改这里）
│   │       ├── cloud_models.dart      # CloudUser / CloudChange / SyncResponse 等模型
│   │       ├── cloud_api.dart         # HTTP 客户端：注册/登录/同步/记录 CRUD
│   │       ├── cloud_auth_service.dart# 登录态管理（GetStorage 持久化）
│   │       ├── cloud_adapters.dart    # 本地数据（Isar/GetStorage）↔ 云端记录 适配与映射
│   │       └── cloud_sync_service.dart# 同步引擎：快照差分、增量拉取、冲突合并、离线重试
│   ├── components/                  # 自定义 UI 组件（MyAppBar、MyLineChart、MyInputField、MySectionCard…）
│   ├── theme/theme.dart             # lightMode / darkMode 与调色板变量
│   └── tools/
│       ├── tools.dart               # 日期、倒计时、UUID、图片落盘等
│       ├── app_version.dart         # 读取安装包真实版本号（PackageInfo）与格式化
│       └── pace_math.dart           # 配速/分段纯计算函数（可单测）
├── assets/
│   ├── images/                      # logo、头像、about 图、尺子图等
│   └── weatherAnimation/            # Lottie 天气动画 JSON（预留）
├── cloudflare/                      # 云端同步服务端（Cloudflare Workers + D1，免费套餐）
│   ├── schema.sql                   # D1 建表 SQL（users / user_seq / records + 索引）
│   ├── src/index.js                 # Worker 完整代码（鉴权、同步、记录 CRUD、数据隔离）
│   ├── wrangler.toml                # Worker 配置（部署前填 database_id）
│   ├── package.json / .dev.vars.example / .gitignore
│   └── test/worker.test.mjs         # 零依赖端到端测试（Node 22 内置 node:sqlite 模拟 D1）
├── docs/cloud-sync.md               # 云端同步部署步骤、接口说明、安全注意事项
├── test/widget_test.dart            # 配速计算 & 田协等级单元测试
├── android/                         # 各平台工程之一：原生桌面小组件在 kotlin/.../widget/（WidgetStore / WidgetRenderer / 3 个 Provider）与 res/layout/widget_*.xml、res/xml/widget_*_info.xml
├── ios/ web/ ...                    # 其余平台工程
├── pubspec.yaml
└── analysis_options.yaml
```

---

## 架构与关键约定

### 1. 启动流程

```text
main()
 ├─ 注册 ErrorWidget.builder（绿色错误页）
 ├─ WidgetsFlutterBinding.ensureInitialized()
 ├─ Database.initialize()   → Isar.open([MarathonSchema, NoteSchema])
 ├─ GetStorage.init()
 ├─ Get.put 全局 Controller：FontScale / Weather / Health / Kit / Timetable / RaceExtra
 ├─ Get.put CloudAuthService / CloudSyncService（登录态恢复、自动同步定时器）
 └─ runApp(BetterFeedback > GetMaterialApp)
       theme: lightMode，darkTheme: darkMode
       themeMode: autoDarkMode ? ThemeMode.system : (isDarkMode ? dark : light)
       builder: Obx → MediaQuery(textScaler: FontScaleController.scale)
       initialRoute: isFirstRun() ? '/welcome' : '/dashboard'
       locale zh_CN，getPages: Routes.pages
```

`isFirstRun()`（`lib/main.dart`）满足任一条件即为首次运行：

1. 没有 `isFirstRun` 键；
2. 本地记录 `buildNumber < 13`（当前阈值，发新版时同步调整）；
3. `isFirstRun == true`。

`/welcome` 点击「进入程序」会写入默认配置：`isFirstRun = false`、`buildNumber`（从 `PackageInfo` 读取当前安装包构建号），初始化 `userName = Guest`、`uuid`、`autoDarkMode = true`、`isDarkMode = false`；仅当本地没有任何赛事/笔记时写入示例数据。

### 2. 数据层（`lib/models/database.dart`）

`Database` 继承 `GetxController`，通过 `ControllerBind` 以 `Get.lazyPut` 注入；`static late Isar isar` 全局单例。所有可观察列表都是 `[...].obs`，页面通过 `Obx` 或 `GetBuilder<Database>` 订阅刷新。

- **`Note`**：`id`（自增）、`text`、`createdTime`、`lastEditedTime`、`cabId`、`isLiked`（默认 `false`，标记「喜欢」后笔记卡片右下角才显示红心；`Database.toggleLikeNote(id)` 切换且不改 `lastEditedTime`；云同步记录中同步 `isLiked` 字段）
- **`Marathon`**：`id`（自增）、`name`、`time`、`start`、`finish`、`hotel`、`packet`、`bibNumber`、`isChosen`

#### `Note.cabId` 分类约定（重要）

| `cabId` | 含义 | 备注 |
| --- | --- | --- |
| `0` | 未完成待办 | 新建待办默认值 |
| `1` | 已完成待办 | 待办勾选即 `0 ↔ 1` 切换 |
| `8` | 图片记录 | `text` 存应用文档目录下的图片路径；笔记列表与时间线都会展示 |
| `10` | 草稿 | 时间线底部输入生成 |
| `250` | 普通笔记 | `addNote()` 默认值 |
| `255` | 置顶笔记 | 设置后笔记列表按 `cabId` 降序让置顶靠前 |

对应的查询规则：

- `currentNotes`：普通笔记/置顶笔记（`cabId > 249`，置顶优先、创建时间倒序）+ 图片笔记（`cabId = 8`，创建时间倒序），合并最多 50 条 → 笔记页
- `todos`：`cabId < 2`，按 `cabId`、`lastEditedTime` 降序 → 待办页
- `lastNotes` / `randomNotes` / `lastTodos`：最近 5 条笔记 / 随机 3 条笔记（首页随机笔记方块）/ 3 条待办 → 首页
- `allNotes`：全部记录按创建时间倒序最多 50 条 → 时间线
- `rawMarathons`：全部赛事按时间升序（不筛选）→ 新版比赛助手
- `stillMarathons`：未过期最近 3 条 → 首页倒计时

#### `Marathon.isChosen` 与 11 种比赛状态

Isar 的 `Marathon` 模型字段保持不变（避免手改生成代码），赛事的扩展信息（比赛类型 `events`、状态 `raceStatus`、抽签日期/时间）按赛事 id 存在 `GetStorage` 的 `race_extras` 中，由 `RaceExtraController` 合并读取。

旧字段 `isChosen` 仍与文字状态双向同步（`lib/models/race_extra.dart`）：

| `isChosen` | 对应文字状态 |
| --- | --- |
| `0` | 未报名 / 未开始 / 弃赛 / 退赛 |
| `1` | 已中签 / 候补中签 / 执裁 / 已完赛 |
| `2` | 未中签 |
| `3` | 待抽签 / 报名中 |

11 种状态见 `raceStatusOptions`；「未确定」分组包含：未报名、未中签、弃赛、退赛、未开始、待抽签、报名中。

### 3. 扩展功能的本地存储（GetStorage JSON）

新增功能不新增 Isar 表、不依赖 `build_runner`，统一由 GetX Controller 管理 `RxList` / `RxMap` 并写入 `GetStorage`：

| 存储 key | Controller | 内容 |
| --- | --- | --- |
| `health_weights` / `health_exercises` / `health_diets` | `HealthController` | 体重（斤，date 唯一）、锻炼（6 项指标 + note）、饮食（三餐饱腹度 0-10 + note） |
| `kit_panels` | `KitController` | 参赛清单分类与物品（首次为空时写入 6 类 65 项种子） |
| `timetable_v1` | `TimetableController` | 课表：visibleDays（显示的星期下标 0=周一…6=周日）、days（显示星期名称，兼容导出）、periods（节次+时间）、cells（`"节次下标_星期下标"` → 班级/老师/地点）；旧版按数组下标存 cells 的数据会自动迁移为星期下标 |
| `race_extras` | `RaceExtraController` | 赛事 id → `{events, raceStatus, lotteryDate, lotteryTime}` |
| `font_level` | `FontScaleController` | `small` / `medium` / `large` |
| `rulerScaleFactor` | 尺子页 | 尺子刻度校准倍率（默认 `1.0`，范围 `0.85`–`1.15`） |
| `autoDarkMode` / `isDarkMode` / `userName` / `uuid` 等 | 设置页 / 抽屉 | 主题与个人配置 |

> 新增同类功能可仿照 `HealthController`：定义带 `toJson/fromJson` 的模型 + `RxList` + `_load/_persist`，在 `main()` 里 `Get.put` 注册即可。

### 3.1 导出全部数据为 Markdown

设置页「导出全部数据（Markdown）」调用 `lib/tools/markdown_exporter.dart`，把本地数据按分类写成独立 `.md` 文件：

| 文件 | 数据来源 |
| --- | --- |
| `待办.md` / `笔记.md` / `草稿.md` / `图片记录.md` | Isar `Note`（按 `cabId` 分组） |
| `马拉松赛事.md` | Isar `Marathon` + `RaceExtraController` 扩展信息（类型/状态/抽签） |
| `体重记录.md` / `锻炼记录.md` / `饮食记录.md` | `HealthController` |
| `参赛清单.md` | `KitController` |
| `课程表.md` | `TimetableController`（节次时间表 + 每日课程表） |

- **Android**：`MainActivity.kt` 通过原生 `MethodChannel('cabbbage/export')` 调 `ACTION_OPEN_DOCUMENT_TREE` 选择保存位置，再用 SAF `DocumentsContract` 写入/覆盖同名文件，无需存储权限。
- **Android 屏幕物理 DPI**：`MainActivity.kt` 另注册 `MethodChannel('cabbbage/display')` 的 `getScreenMetrics`，返回 `xdpi` / `ydpi` / 像素尺寸，供尺子页换算真实厘米刻度（取不到时退回对角线 6.36 英寸估算，并可用校准按钮修正）。
- **桌面端**：自动写入 `下载/开笔记Markdown/`（无下载目录则用应用文档目录）。
- 导出为覆盖同名文件的操作，不会修改 App 内数据。

### 4. 路由与依赖注入

- 所有页面在 `lib/routes.dart` 的 `Routes.pages` 注册，统一挂载 `ControllerBind()`（负责 `SettingsController`、`Database`）。
- 新扩展 Controller 在 `main()` 中 `Get.put(..., permanent: true)` 全局注册，页面直接 `Get.find<XxxController>()`。
- 页面跳转使用 `Get.toNamed('/xxx', arguments: ...)`；赛事编辑页通过 `arguments` 接收 `{marathon, extra, date}`。
- 部分列表页用 `GetBuilder<Database>`（而非 `Obx` 包 `ListView`），这是历史踩坑后的写法，改动时保留即可。

### 5. 主题与字体

- `theme/theme.dart` 导出 `lightMode`、`darkMode` 与调色板常量；页面使用 `Theme.of(context).colorScheme.primary / inversePrimary / tertiary` 等语义色，改配色优先改 `theme.dart`。
- 字体档位由 `FontScaleController` + `GetMaterialApp.builder` 里的 `MediaQuery(textScaler)` 实现，设置页切换后全应用即时生效并持久化。
- 主题模式由 `themeMode` 控制：自动模式 = `ThemeMode.system`；手动模式 = 浅色/深色。

### 6. 云端同步（可选，Cloudflare Workers + D1）

不登录时 App 完全是本地应用；云同步 Worker 已部署在 `https://cabbbage-sync.ixxj.com`（Cloudflare Worker `cabbbage-sync` + D1 `cabbbage-db`，地址已写入 `lib/services/cloud/cloud_config.dart` 的 `baseUrl`），可在「设置 → 云端同步」注册 / 登录并跨设备同步。完整部署步骤、接口表、安全注意事项见 **[docs/cloud-sync.md](docs/cloud-sync.md)**。

- **服务端**（`cloudflare/`）：`schema.sql` 三张表（`users` / `user_seq` / `records`），`src/index.js` 提供 `/api/auth/register`、`/api/auth/login`、`/api/auth/logout`、`/api/me`、`/api/sync`、`/api/records` CRUD；密码 PBKDF2-SHA256（100,000 次迭代 + 随机盐），token 为 HS256 JWT（30 天）；**所有 SQL 都以 `user_id = ?` 过滤，`user_id` 只来自 token 校验结果**；冲突按 `updatedAt` Last-Write-Wins，删除写墓碑。
- **客户端**（`lib/services/cloud/`）：`CloudAuthService` 负责登录态（GetStorage 持久化，重启免登录）；`CloudSyncService` 负责同步：本地当前数据 vs「影子状态」做差分 → 分批推送（每批 ≤ 20 条）+ 按 `cursor` 增量拉取 → `CloudAdapters` 写回 Isar / GetStorage 并调用各 Controller 的 `reload()` 刷新界面。笔记的 `isLiked` 也随笔记记录同步（旧云端记录无此字段时保留本地值）。
- **离线与重试**：本地读写永远不依赖网络；网络异常 / 5xx 时按 10s、30s、1m、3m、5m 退避重试，回前台与每 45 秒也会自动同步（同步页可关自动同步或手动立即同步）。
- **账号切换**：本机数据首次绑定账号后记录 `cloud_owner_uid`；登录其他账号会弹窗确认「清空本机数据并以新账号云端为准」，首轮只拉取不上传，避免串号。新设备 / 重装后首次登录已有账号时会先探测云端：云端为空则上传本机数据；云端已有数据则先拉取云端，清单 / 课表以云端为准，并删除本机首次进入时写入的内置示例笔记 / 示例赛事，不把默认种子重复上传（旧版本遗留的重复种子由启动时的一次性清理 `Database.cleanupDuplicateSeedData()` 处理，删除副本后随下次同步在云端一并删除）。
- **同步范围**：笔记 / 待办 / 日记 / 图片记录文本、马拉松赛事及扩展状态、体重 / 锻炼 / 饮食、参赛清单、课程表、`userName` / `font_level` / `rulerScaleFactor` / `autoDarkMode` / `isDarkMode`；**不同步**图片文件本身与 `uuid` / 版本号等设备信息。
- **集合与 record_id 映射**：`notes`、`marathons` 用本地 id → 云端 uuid 映射（`cloud_map_notes` / `cloud_map_marathons`）；`race_extras` 按赛事云端 uuid；`health_*` 用日期；`kit_panels` 用条目 id；`timetable` 固定 `default`；`settings` 用设置 key（服务端数据写回本地时有白名单校验）。


### 7. Android 桌面小组件（2026-12-24 新增）

三个可单独添加到系统桌面的 AppWidget，界面按仪表盘 `MyDashboardTile` 卡片还原（圆角 16dp、15dp 内边距、15sp 加粗标题 + 右侧 12sp 次要文字、正文 15sp；日间卡片 `#E9E9E9` / 夜间 `#323232`，颜色在 `res/values/colors.xml` 与 `res/values-night/colors.xml`）：

| 组件 | Provider / 布局 | 尺寸 | 内容与交互 |
| --- | --- | --- | --- |
| 马拉松比赛助手 | `MarathonWidgetProvider` / `widget_marathon.xml` | 4×2 | 最近 3 场未开始赛事：赛事名 + 大号倒计时数字 + 「天」（与 `Tools.diffDays` 一致：`(time-now).inDays + 1`，渲染时按当前时间重算并剔除已过期场次）；点击整卡 → `/marathon` |
| 待办事项 | `TodoWidgetProvider` / `widget_todo.xml` | 4×2 | 最近 3 条待办：勾选框（已完成 = 绿色实心勾 + 删除线 + 次要色，对应 `MyCheckbox`）+ 单行文字；右上角「＋」→ `/todo?add=1`（`TodoPage` 自动弹出新增待办对话框），其余区域 → `/todo` |
| 随机笔记 | `NoteWidgetProvider` / `widget_note.xml` | 4×3 | 仪表盘 `randomNotes` 的 3 条笔记：绿色圆点 `#9CCC65` + 最多两行文字（空白压缩与仪表盘一致）；点击整卡 → `/note` |

**数据链路（不依赖 Flutter 进程存活）**：

1. `Database.fetchNotes()` / `fetchMarathons()` 末尾调用 `WidgetBridge.sync(this)`（120ms 防抖，合并多次刷新），把 `stillMarathons` / `lastTodos` / `randomNotes` 打包成 JSON（`marathons: [{name,time}]`、`todos: [{text,done}]`、`notes: [text]`），经 `MethodChannel('cabbbage/widget')` 的 `updateWidgets` 发给原生；App 启动、回到前台、设置页「立即刷新」也会同步。
2. `MainActivity` 收到后由 `WidgetStore.savePayload()` 写入 SharedPreferences `cabbbage_widgets`，再调 `WidgetRenderer.updateAll()` 用 `RemoteViews` 刷新三个 Provider 的所有实例。原生读不到快照时显示「打开「开笔记」后自动同步」。
3. 刷新时机：三个 `appwidget-provider` 均设 `updatePeriodMillis = 1800000`（30 分钟），`BaseWidgetProvider` 另外监听 `DATE_CHANGED` / `TIME_SET` / `TIMEZONE_CHANGED` / `LOCALE_CHANGED` 让倒计时跨天及时变化；数据本身在 App 内任何增删改后即时推送。
4. 点击路由：`PendingIntent` 带 `cabbbage_widget_route` extra 打开 `MainActivity`（`singleTop`）→ `onCreate`（冷启动）/ `onNewIntent`（已在前台或后台）把路由交给 Flutter（`getLaunchRoute` 拉取 + `onRoute` 回调推送）→ `WidgetBridge` 用 GetX 跳到白名单路由 `/marathon`、`/todo`、`/note`、`/todo?add=1`。还在欢迎页或导航未就绪时先暂存，`DashboardPage` 首帧后消费；当前已在目标页时不重复压栈。
5. 设置页新增「桌面小组件」入口：展示添加步骤（长按桌面 → 添加小部件 → 开笔记）与「立即刷新」按钮（`WidgetBridge.syncNow()`）。

> 构建兼容：`gal` 2.3.3 的 `android/build.gradle` 会读取 `flutter.compileSdkVersion`，而 Flutter 3.24.5 只在 `:app` 创建该扩展、插件工程读不到会报 `Could not get unknown property 'flutter'`。`android/build.gradle` 因此给非 app 子工程补了 `ext.flutter` 默认值（compileSdk 34 / minSdk 21 / targetSdk 34 / ndk 23.1.7779620）；升级 Flutter 后可再观察是否还需要。

---

## 快速开始

### 环境要求

- Flutter SDK：3.x（Dart `>=3.2.2 <4.0.0`）
- 如需重新生成 Isar 模型代码：`isar_generator` + `build_runner`（已在 `dev_dependencies`）

### 运行

```bash
flutter pub get
flutter run
```

### 修改 Isar 模型后重新生成代码

```bash
dart run build_runner build --delete-conflicting-outputs
```

> `note.g.dart` 与 `marathon.g.dart` 是生成文件，不要手改；改字段请改 `note.dart` / `marathon.dart` 后重新生成。新增健康/清单/课表等功能无需跑 `build_runner`。

### 测试

```bash
flutter test
```

当前 `test/widget_test.dart` 覆盖配速换算、配速员分段表、田协等级边界、主题按钮对比度等纯逻辑。

### 构建

```bash
# Android（版本号规则：两位年份.月日.时分，如 26.1223.1958）
# 只打 arm64-v8a 单架构包（安装包约 10MB；build.gradle 已固定 abiFilters=arm64-v8a，--target-platform 让 Flutter 只生成 arm64 引擎）
flutter build apk --release --target-platform android-arm64 --build-name="26.1223.1958" --build-number=26122319

# iOS
flutter build ios --release
```

### 发布到 GitHub Releases

1. 构建：`flutter build apk --release --target-platform android-arm64 --build-name="26.1223.1958" --build-number=26122319`；
2. 产物在 `build/app/outputs/flutter-apk/app-release.apk`，重命名为 `Cabbbage.<version>.apk`；
3. 推送 tag `v<version>` 并在 GitHub 创建 Release，上传上述 APK。

- Release 签名密钥（PKCS12）保存在仓库外 `Desktop/cabbbage_keystore/cabbbage-keystore.jks`（切勿提交），构建前复制到 `android/app/cabbbage-keystore.jks`（已被 `android/.gitignore` 忽略）；`android/app/build.gradle` 已显式指定 `storeType 'PKCS12'`，密码在构建配置中。

### 清理缓存

```bash
flutter clean          # 清项目构建产物，之后重新 flutter pub get / flutter run
flutter pub cache clean  # 清 Flutter 包缓存（谨慎，会影响其他项目重新拉包）
```

---

## 开发指南（频繁改代码先看这里）

### 常改位置速查

| 我想改… | 去这里 |
| --- | --- |
| 首页布局、健康概览、快捷按钮 | `lib/pages/dashboard_page.dart` |
| 笔记/赛事的 Isar 增删改查、排序、数量限制 | `lib/models/database.dart` |
| `Note` / `Marathon` 字段 | `lib/models/note.dart`、`marathon.dart` → 重新 `build_runner` |
| 待办交互 | `lib/pages/todo_page.dart`、`lib/components/my_checkbox.dart` |
| 笔记编辑菜单 / 自动保存 / 所见即所得编辑器 | `lib/pages/notePage/note_editor.dart`、`edit_note_page.dart`、`new_note_page.dart` |
| 笔记卡片样式 / 菜单 / 喜欢红心 | `lib/components/my_card.dart` |
| 分享图片模板 / 预览与保存相册 | `lib/pages/notePage/note_share_templates.dart`（6 套模板与 `NoteShareCard`）、`lib/pages/notePage/share_note_page.dart` |
| 体重 / 锻炼 / 饮食 页面与算法 | `lib/pages/healthPage/health_style.dart`、`weight_tab.dart`、`exercise_tab.dart`、`diet_tab.dart`、`lib/controllers/health_controller.dart` |
| 赛事列表/月历/状态颜色 | `lib/pages/race_assistant_page.dart`、`lib/models/race_extra.dart` |
| 赛事新增/编辑表单 | `lib/pages/raceEditPage/race_edit_page.dart` |
| 配速算法 / 分段表 | `lib/tools/pace_math.dart`、`lib/pages/pace_calculate_page.dart` |
| 田协标准数据 | `lib/models/rank_standard.dart`、`lib/pages/rank_page.dart` |
| 参赛清单默认物品 / 状态 / 拖动排序 | `lib/models/kit_data.dart`、`lib/controllers/kit_controller.dart`（`movePanel` / `moveItemTo` / `setAllPanelsExpanded`）、`lib/pages/checklist_page.dart`、`lib/pages/checklistPage/checklist_style.dart` |
| 课程表课节数 / 显示星期 / 默认时间与顺延算法 / 单元格高亮 | `lib/controllers/timetable_controller.dart`、`lib/pages/timetable_page.dart`、`lib/pages/timetablePage/timetable_style.dart`、`timetable_settings_sheet.dart`、`period_time_sheet.dart` |
| 尺子刻度绘制 | `lib/pages/ruler_page.dart` |
| 设置页 / 字体档位 / 主题切换 | `lib/pages/settings_page.dart`、`lib/controllers/font_scale_controller.dart` |
| 新增页面 | `lib/pages/` 新建 + `lib/routes.dart` 注册路由 + 在 `my_drawer.dart` 或 `grid_page.dart` 加入口 |
| 全局配色 / 日夜主题 | `lib/theme/theme.dart` |
| 通用组件 | `lib/components/my_*.dart` |
| 日期/倒计时/UUID/图片落盘 | `lib/tools/tools.dart`；版本号读取与格式化 `lib/tools/app_version.dart` |
| 版本号与检查更新 | `lib/pages/about_page.dart`（关于页与更新弹窗）、`lib/services/update_service.dart`（GitHub Releases 查询/下载/安装），原生安装通道见 `MainActivity.kt`（`canInstallPackages` / `openInstallPermissionSettings` / `installApk`）、`AndroidManifest.xml` 的 `FileProvider` 与 `REQUEST_INSTALL_PACKAGES`、`res/xml/file_paths.xml` |
| 首次运行初始化数据 | `lib/pages/welcome_page.dart`、`lib/main.dart` 的 `isFirstRun()` |
| 云端同步（Worker 地址、同步范围、登录页） | `lib/services/cloud/cloud_config.dart`（`baseUrl` 与集合名）、`cloud_adapters.dart`（本地 ↔ 云端映射）、`cloud_sync_service.dart`（同步引擎）、`lib/pages/cloud_sync_page.dart`；服务端在 `cloudflare/src/index.js`、`cloudflare/schema.sql`；部署文档 `docs/cloud-sync.md` |

### 新增页面模板

1. 在 `lib/pages/` 下创建页面（遵循 `const XxxPage({super.key})` 写法）；
2. 在 `lib/routes.dart` 的 `Routes.pages` 中新增 `GetPage`，通常带上 `binding: ControllerBind()`；
3. 在抽屉 `lib/components/my_drawer.dart` 或宫格 `lib/pages/grid_page.dart` 添加入口；
4. 页内 AppBar 优先用 `MyAppBar(title: '标题')`，并复用 `MySectionCard` / `MyInputField` / `MyLineChart` 保持风格统一。

### 组件命名约定

- 自定义组件统一放在 `lib/components/`，文件名和类名以 `My` 开头（如 `my_app_bar.dart` → `MyAppBar`）；
- 页面私有子组件放在对应 `pages/xxxPage/` 子目录，文件名同样带 `my_` 前缀。

---

## 版本发布清单

版本号规则：统一为「两位年份.月日.时分」三段式（24 小时制），如 `26.1223.1958`；Android `versionCode` 取 `YYMMDDHH`（如 `26122319`，上限 2100000000，可沿用至 2099 年）。

每次发版按顺序检查：

1. `pubspec.yaml`：`version: <YY.MM.DD>+<YYMMDDHH>`（如 `26.12.23+26122319`，仅用于对齐构建号，展示名由 build-name 指定）；
2. `lib/pages/welcome_page.dart`：无需手动改版本号（`buildNumber` 已改为从 `PackageInfo` 自动读取）；
3. `lib/main.dart`：`isFirstRun()` 中的 `buildNumber` 阈值（当前 `< 13`）按需调整——调大后老用户升级会再次进入欢迎页；
4. 如有 Isar 模型变更：执行 `build_runner` 并确认旧数据兼容；
5. 构建：`flutter build apk --release --target-platform android-arm64 --build-name="26.1223.1958" --build-number=26122319`（只保留 arm64-v8a）；
6. 关于页「检查更新」读取 GitHub 仓库 `lintex/cabbbage` 的最新 Release：并行请求 GitHub API 与 `releases.atom` 订阅源（无 API 限流，带完整更新说明），两者都失败时才回退到 `releases/latest` 重定向（仅有版本号）；`tag_name` 形如 `v26.1223.1958`，安装包取 Release 中的 `.apk` 资产；**发版时必须创建 Release、打 `v<完整版本号>` tag 并上传 `Cabbbage.<完整版本号>.apk`**，否则客户端检查更新会提示「已是最新版本」或找不到安装包。

---

## 常见问题

**Q：新增的健康/清单/课表/赛事状态等数据存在哪？怎么清空？**
A：都通过 `GetStorage` 存在本地（key 见上文「扩展功能的本地存储」）；开发期卸载重装或清除应用数据即可重置。Isar 数据同样存于 `getApplicationDocumentsDirectory()`。

**Q：改了 Isar 模型字段后编译报错找不到 getter？**
A：执行 `dart run build_runner build --delete-conflicting-outputs` 重新生成 `.g.dart`。

**Q：明明已经打开过 App，还是每次进欢迎页？**
A：检查 `isFirstRun()` 三个条件：是否有 `isFirstRun` 键、本地 `buildNumber` 是否小于阈值 13、`isFirstRun == true`。

**Q：首页/列表数据不刷新？**
A：Isar 侧：`Database` 写操作后调用 `update()` 并重新 `fetchNotes()` / `fetchMarathons()`；JSON 侧：修改 `RxList` / `RxMap` 时用 `assignAll` 替换整表（`KitController` 统一走 `_commit`）。`Obx` 只对真正读取过的 `.obs` 敏感。

**Q：为什么改马拉松状态后旧页面还能工作？**
A：文字状态保存在 `race_extras`（按赛事 id），同时会换算回 `isChosen` 写回 Isar，旧查询（首页倒计时等）仍正常；`Marathon` 模型本身未改，旧数据会自动映射为文字状态（见 `statusFromChosen`）。

**Q：`flutter pub get` 慢或失败？**
A：可切换国内镜像源；若遇到奇怪的构建缓存问题，按 `flutter clean` → `flutter pub get` 顺序处理。

**Q：云端同步怎么开启？同步页提示「尚未配置」怎么办？**
A：按 `docs/cloud-sync.md` 部署 `cloudflare/` 里的 Worker（创建 D1 → 导入 `schema.sql` → `wrangler secret put AUTH_SECRET` → `wrangler deploy`），把得到的地址填进 `lib/services/cloud/cloud_config.dart` 的 `baseUrl` 即可。不部署也不影响本地功能。

**Q：多设备/换账号同步会串数据吗？**
A：服务端所有记录以 `(user_id, collection, record_id)` 为主键，`user_id` 只取自 token，接口不会信任请求里的 `user_id`；同一台设备切换账号时会弹窗确认清空本机数据并以新账号云端为准。

**Q：同步冲突怎么处理？**
A：按记录维度的 Last-Write-Wins：每条记录带最后修改时间 `updatedAt`，服务端只接受不旧于现有版本的写入，被覆盖一方的本地会自动采纳服务端版本。图片记录只同步路径文本，不同步图片文件。

**Q：安卓桌面小组件怎么添加？数据不更新怎么办？**
A：长按桌面空白处 → 添加小部件 / 窗口小工具 → 找到「开笔记」，可分别添加「马拉松比赛助手」「待办事项」「随机笔记」三个组件（App 内「设置 → 桌面小组件」也有说明和「立即刷新」按钮）。组件数据在 App 启动、数据变化、回到前台时自动同步；倒计时每 30 分钟及跨天 / 改时间 / 改时区时由系统触发重绘。刚安装后若组件显示「打开「开笔记」后自动同步」，打开一次 App 即可写入快照。

**Q：桌面图标为什么显小 / 以后怎么换图标？**
A：Android 8.0+ 使用自适应图标：前景画布 108dp，但桌面只显示中心 **72dp（可见区）**，真正保证不被圆角/圆形遮罩切到的安全区是中心 66dp 圆——所以**桌面看到的大小 = 画布占比 × 1.5**。本项目在 `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`（及 `ic_launcher_round.xml`）配置了白色背景 `drawable/ic_launcher_background.xml` + 前景 `@mipmap/ic_launcher_foreground`；各密度前景 PNG 在 `mipmap-*/ic_launcher_foreground.png`（108dp 换算尺寸，**图案占画布 50% = 可见区 75%**，四周留白约 12.5%，不会顶出格子），旧系统用的白底图标在 `mipmap-*/ic_launcher.png`（图案 66%）。替换图标：改好 `assets/images/logo.png` 后运行 `python3 tools/gen_icons.py` 即可一并重生 Android / 网页 / iOS / macOS / Windows 全部图标。注意前景占画布比例不要超过 61%（66dp/108dp），否则会顶出可见区被桌面遮罩裁切。

---

## 已知遗留与待办

- **旧版马拉松页面**：`lib/pages/marathon_page.dart`、`marathon_page2.dart`、`marathonPage/` 与 `marathon_controller.dart` 是早期实现；当前 `/marathon` 路由已切换到新版 `race_assistant_page.dart` + `raceEditPage/race_edit_page.dart`，改功能别改错文件。
- **旧路由保留**：`/newMarathon`、`/editMarathon`、`/marathonDetail` 仍指向旧页面，仅作兼容，可后续移除。
- **设置页备份**：`lib/pages/settings_page_bak.dart` 为历史备份，可删除。
- **天气模块**：`lib/models/weather_model.dart` 与 `assets/weatherAnimation/` 下的 Lottie 动画目前没有页面调用，为后续功能预留。
- **包名**：Android `applicationId` 为 `com.ixxj.cabbbage`（2026-12-24 由 `com.example.xiao_note` 迁入，供 OPPO 应用验证）；iOS Bundle ID 仍为 `com.example.xiaoNote`。
- **未使用的依赖**：`provider` 当前未被引用，可在后续整理。
- **原小程序未迁移**：微信登录、知晓云云同步/上传下载（依赖小程序账号与 BaaS），以及纯占位的 `plan` 训练课表页；云同步已改为可选的 Cloudflare Workers + D1 方案（`cloudflare/`、`docs/cloud-sync.md`）。
- **云端同步的已知取舍**：图片文件本身不同步（仅同步路径文本，后续可接 R2）；无邮箱验证 / 找回密码 / 刷新 token；登出默认清本地 token，`POST /api/auth/logout {"all":true}` 才会让该账号所有 token 立即失效；客户端使用 `dart:io`，不支持 Flutter Web。

---

## 相关链接

- 仓库：<https://github.com/lintex/cabbbage>
- 作者：<https://github.com/lintex>
- 反馈邮箱：`cabbbage@qq.com`（App 内「反馈」自动附带截图）
