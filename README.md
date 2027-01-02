# Cabbbage · 开笔记

![开笔记](https://img.shields.io/badge/Cabbbage-%E5%BC%80%E7%AC%94%E8%AE%B0-green)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%3E%3D3.2.2-0175C2?logo=dart&logoColor=white)
![License](https://img.shields.io/badge/License-未声明-lightgrey)

> 一个用 Flutter 写的「又卷又菜」的个人效率 + 跑步助手 App：**笔记 · 待办 · 日记 · 健康记录（锻炼/饮食/体重） · 比赛助手 · 参赛记录 · 执裁记录 · 配速工具 · 田协等级 · 参赛清单 · 课程表 · 小西语录 · 尺子**，一个都不少。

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

**Cabbbage（开笔记）** 是一款跨平台（主要面向 Android / iOS）的本地优先效率 & 跑步工具。所有数据都保存在设备本地，无需登录、无需联网即可使用；**另可选登录账号，把数据同步到自己的 Cloudflare（Workers + D1 + R2，免费套餐即可，见 [docs/cloud-sync.md](docs/cloud-sync.md)）实现多设备同步**：

- 结构化数据（笔记、待办、马拉松赛事）用 **Isar 3** 数据库；
- 扩展功能（健康记录、参赛清单、语录、可编辑课表、赛事扩展字段、字体档位等）用 **GetStorage 存 JSON**，不需要重新生成 Isar 代码；
- 轻量配置（主题、昵称、UUID、版本号）也存 `GetStorage`；
- 云端同步（可选）：Cloudflare Worker + D1 提供注册 / 登录 / 登出与增量同步接口，按 `user_id` 严格隔离；Cloudflare R2 存放笔记图片附件（同样按账号前缀隔离，未开通 R2 时自动降级为只同步文字）；本地读写不依赖网络，断网照常使用，网络恢复后自动同步。

- 当前版本：`27.0101.2348`（`pubspec.yaml` 写作 `27.01.01+27010123`，构建时用 `--build-name=27.0101.2348 --build-number=27010123`）
- 视觉风格：全项目已改为 **iOS 26 风格「液态玻璃」（Liquid Glass）**，基于社区标准包 `liquid_glass_widgets`（详见下文「液态玻璃视觉」）；界面配色统一收敛到 `lib/theme/app_colors.dart` 的 8 个标准色系（详见「统一调色板」）
- 版本规则：统一使用「两位年份.月日.时分」三段式，如 `26.1223.1958`（月日四位、24 小时制两位时分）；Android `versionCode` 取 `YYMMDDHH`（如 `26122319`，不超过 2100000000）
- 状态管理：**GetX**（路由、依赖注入、响应式）
- 融合自「小西跑步助手」微信小程序（XiaoxiTools）的全部实用功能，并修复了原 cabbbage 的多处缺陷

---

## 功能清单

| 模块 | 入口路由 | 说明 |
| --- | --- | --- |
| 仪表盘 | `/dashboard` | **主页容器 `HomePagerPage`**：横向 `PageView` 承载 仪表盘 → 日记 → 健康记录 三页（左滑依次进入，右滑退回；三页共用外层抽屉，各页导航栏左侧菜单键都打开同一个抽屉；日记 / 健康页按系统返回先回仪表盘）。**健康记录页**内部 4 个 Tab 只允许点击顶部 Tab 切换（禁用左右滑动，外层三页横向滑动照常）；键盘弹出时锁住横向翻页；抽屉里的「仪表盘」在日记 / 健康记录页点击会切回仪表盘页。第 0 页即原仪表盘：**顶部全局搜索框**（与其他卡片同款液态玻璃面板，作为滚动内容第一项随页面滚动，180ms 防抖搜索全 App 数据：笔记 / 日记 / 待办 / 参赛记录 / 比赛助手 / 体重 / 锻炼 / 饮食 / 性生活 / 月经 / 喝酒 / 参赛清单 / 课程表，按类型分组并高亮关键词，点击结果直达对应页面/详情）、赛事倒计时列表、**健康记录概览**（今日锻炼 / 今日饱腹 / 最新体重）、最近待办（可直接新建）、笔记横滑卡片、**随机笔记**（逐条点击进入笔记详情，「全部 ›」进入笔记页）、快捷输入（相册图片 / 新建待办 / 剪贴板一键记录 / 新建日记弹窗）、随机语录页脚（点击进入该语录对应笔记详情） |
| 日记时间线 | `/timeline` | 顶部日期选择条（最近 14 天 + 日历按钮任选历史日期，圆点标记有记录的日期）；点选日期后按创建时间倒序展示当天记录（含日记，最新在上），**每页 20 条、滚动到底部自动加载更早的记录**，顶部显示当天真实总条数，显示时间轴与时刻；时间线上按固定时间点插入「晚上」（18:00）、「中午」（12:00）、「早上」（8:00）分割线：分割线固定在对应时刻的位置，晚于该时刻的记录在分割线上方、该时刻及更早的记录在分割线下方（18:00 的晚餐、12:00 的午餐、08:00 的早餐紧随各自分割线之后，09:59 这类晚于 8:00 的记录排在「早上」分割线上方）；仅当当前时间已到达该时间点才显示，如下午只显示早上与中午；历史日期全显示、未来日期不显示，当天没有记录也显示；记录正文按编辑页同款所见即所得样式渲染 Markdown（标题 / 加粗 / 引用 / 行内代码）；底部输入框左上角以纯文本显示添加时间（仅 `HH:mm`，点击可修改），发送后生成日记（`cabId = 10`）；内容每行开头写 `HH:mm` 会自动识别为该条日记的添加时间（时间后为正文，支持多行多条；不带时间的行并入上一条，没有时间的整段默认当前时间），历史日期下补记自动归入所选日期，双击进入编辑；自动汇入 App 内所有记录（除设置类外）：体重、锻炼（按次拆成逐项记录，如「做了10个俯卧撑」「做了20个仰卧起坐」分别按时间显示）、饮食（三餐拆分，按 8:00 / 12:00 / 18:00 固定时刻显示，紧跟「早上 / 中午 / 晚上」分割线下方显示「早上7分饱，吃了…」）、性生活（每条按记录时刻显示方式与硬度 / 愉悦星级）、经期（经期内每天显示第几天与起止日期）、喝酒（主人 / 同喝 / 地点 / 酒水 / 醉酒 / 花费 / 备注）、参赛记录（赛事名称 / 项目 / 地点 / 成绩 / 排名 / 完赛比例），与日记按时间倒序混排，点击可跳到对应页面，新增或修改后时间线与日期条圆点自动刷新；列表顶部为「AI 总结」卡片（经云同步 Worker 调用智谱 GLM Flash，按天缓存在本机，日记内容更新后提示刷新重新生成） |
| 笔记 | `/note` | 笔记列表（置顶优先、创建时间倒序，含图片记录），**每页 20 条，滚动到底部自动加载下一页**（取消原来的 50 条上限）；顶部**笔记搜索框**（液态玻璃样式，作为滚动内容第一项随笔记列表一起滚动；160ms 防抖，按标题/正文/日期实时检索普通与置顶笔记，结果在列表位置展示并高亮命中关键词，数据变化后自动刷新；搜索前后保持同一套列表结构，不打断拼音输入法组合输入）。卡片为平铺半透明样式（不用液态玻璃边框，仅保留半透明底色 `glassFlatFill`）；卡片正文按编辑页同款所见即所得样式渲染 Markdown（标题 / 加粗 / 引用 / 行内代码），超过 5 行折叠为「… 展开 / 收起」；点击看详情、双击编辑、长按复制/删除，右上角菜单可置顶 |
| 笔记详情 / 新建 / 编辑 | `/noteDetail`、`/newNote`、`/editNote` | **笔记详情页**（`/noteDetail`，支持 Note / id / Map 参数）：顶部标题栏 + 更多菜单（复制内容 / 转成笔记·待办·日记 / 删除），**一张液态玻璃卡片**（顶部信息区：类型图标、置顶 / 喜欢 / 日记 / 待办 / 已完成 / 图片 / N图 / N字标签、创建时间、编辑时间；细分割线下方为正文区：17/1.85 阅读排版 Markdown、图片九宫格点击全屏预览、待办可勾选完成），底部固定操作栏（编辑 / 置顶 / 喜欢 / 分享），返回后自动刷新。编辑页：**300ms 防抖自动保存**、菜单支持 置顶 / 复制 / 保存 / 删除 / **笔记↔待办↔日记 互转**，日记顶部有「记录时间」条（点击可修改记录的日期与时分，立即保存并同步）；工具栏支持加粗、行内代码、引用、粘贴；新建保存前校验非空；图片笔记详情直接显示图片 |
| 待办 | `/todo` | 待办项为平铺半透明卡片（不用液态玻璃边框，仅保留半透明底色）、**圆形选择框**（未完成灰色空心圆 / 已完成主题绿实心圆 + 白色对勾）勾选切换完成、点击文字进入编辑弹窗（小标题 + 大输入框，灰色取消按钮 / 绿色保存按钮）、左滑删除（红色按钮内图标与「删除」一行显示，二次确认）或长按弹出编辑 / 删除面板、未完成优先排序；**每页 20 条，滚动到底部自动加载下一页**（取消原来的 50 条上限）；右下角浮动按钮新增 |
| 健康记录 | `/health` | 四 Tab：**锻炼**（俯卧撑/仰卧起坐/深蹲/哑铃弯举/跑步 km/骑行 km + 每日步数 + 备注，力量与有氧两张归一化曲线，含均值虚线；输入变化 500ms 后自动保存，切换日期 / 离开页面立即保存，无需保存按钮；每次新增的单项按当前时间写入当天逐项记录，供日记时间线分别显示，2 分钟内同项连续输入自动合并；数值输入框聚焦时自动清掉占位的 0，失焦时若为空则恢复显示 0）；**饮食**（三餐饱腹度 0-10 + 每餐食物内容，总体备注已去掉，改动滑块 / 文字 450ms 后自动保存、切换日期 / 离开页面立即保存，无需保存按钮；**AI 热量分析**：一键调用 Worker 的 `POST /api/ai/calories` 估算每餐与全天热量，结果随饮食记录本地保存并云同步；30 天三色曲线、历史记录显示食物摘要与合计热量）；**体重**（单位统一为斤，滑块以上一次记录为基准 ±10 斤、0.1 斤步进，可补录前 3 天、近 30 天曲线、历史日增减、删除；旧版按公斤数值保存的记录读取时自动 ×2 换算为斤）；**日历**（每个日期是一个圆角矩形色块，有数据时在日期下方显示对应小图标 —— 体重、早餐/午餐/晚餐、步数、俯卧撑/仰卧起坐/深蹲/哑铃弯举/跑步/骑行，无数据不显示；底部为图标图例；按周动态计算行高，图标少或没有的周自动变矮）。页面顶部概览栏（顺序：今日锻炼 / 今日饱腹 / 体重）与 Tab 切换条放在 `NestedScrollView` 头部 sliver 中，随各 Tab 内容一起滚动；体重步进器在窄屏下自适应缩放数值，左右加减按钮不再被裁切。每天一条，按日期覆盖 |
| 性生活记录 | `/sexlife` | 日历视图记录每次性生活时间、方式多选（17 项，弹窗内为按文字宽度自适应的紧凑胶囊，一行排多个）、硬度五星、愉悦度五星；日历格子与记录/经期条目改为无描边的柔和底色设计（选中日期仅保留主题粉色细环 + 淡粉光晕，今天用淡粉底 + 粉色粗体数字区分）；支持记录月经开始/结束日期，并在日历中标记经期、推算排卵日与易孕期；已接入云同步 |
| 喝酒记录 | `/drink` | 列表 / 日历双视图；记录日期与时段（早上 8:00 / 中午 12:00 / 晚上 19:00，同一天按时间排序）、主人家、跟谁喝（多选，可搜索新增并保存常用人名）、地点、白酒(两)、白酒牌子、几瓶啤酒、啤酒品牌、醉酒程度五星、花费、备注；已接入云同步 |
| 马拉松比赛助手 | `/marathon` | 升级版：**列表 / 月历双视图**；三组折叠（已确定 / 未确定 / 已过期）；**11 种比赛状态**（未开始/已中签/执裁/待抽签/已完赛/报名中/候补中签/未报名/未中签/弃赛/退赛）；抽签日期 + 「距抽签 N 天」提示；报名截止日期/时间 + 「距报名截止 N 天 / 今天报名截止 / 报名已截止」提示（卡片与详情页均显示）；列表视图**每页 20 条，滚动到底部自动加载下一批**（日历视图仍用全量赛事）；新增 / 编辑 / 删除；点击日历里的周日空档可直接按该日期新建 |
| 比赛新建 / 编辑 | `/raceEdit` | 全字段表单：赛事名称、比赛时间（日期+时间）、比赛类型（马拉松/半程马拉松/越野赛/健康跑/其他）、比赛状态、报名截止日期/时间（可清除）、抽签日期/时间、起点、终点、酒店、领物点、参赛号 |
| 参赛记录 | `/raceRecords` | 比赛参赛记录（详情走共用的 `/raceDetail`、编辑 `/raceRecordEdit`）：列表卡片为**液态玻璃卡片**（顶部项目/级别标签 + 日期，中间赛事名称、地点备注，底部「完赛成绩 ｜ 完赛比例 + 排名/人数」整合展示，空数据不显示，不再显示「第 N 场」票根编号；卡片右侧空白处用超大号淡色数字作背景展示当前是第几场（取记录序号 `no`，缺序号时按列表位置推算））；顶部仅汇总「共 N 场」；内置用户表格的 **66 场**参赛记录种子（`rr_seed_001`–`rr_seed_066`），按比赛日期**倒序**排列（最新比赛在最上面，同一天按场次倒序）；字段含赛事名称、比赛日期/起跑时间、比赛项目（**单选**）、省份 / 城市（**单选**，城市可搜索或手动输入）、赛事类型（原「赛事级别」，**多选**）、参赛号、完赛成绩、排名（当前项目排名）、完赛人数、项目人数、总人数、全马个数、起点、终点、酒店、领物点、跑鞋、备注；**完赛比例自动计算**：排名 ÷ 当前项目完赛人数，没有完赛人数时 ÷ 项目人数，再没有则 ÷ 总人数（四舍五入到整数，与表格「比例」列一致）；支持新增 / 编辑 / 删除；**比赛助手里标记为「已完赛」的赛事自动添加到这里**（按赛事名称 + 日期去重，赛事名称/时间/参赛号/起终点/酒店/领物点自动带入，比赛类型映射为比赛项目）；已接入云同步 |
| 执裁记录 | `/refereeRecords` | 记录执裁过的赛事（编辑 `/refereeRecordEdit`）：结构与参赛记录一致——顶部「共 N 场」汇总 pill +「添加记录」按钮；列表卡片为液态玻璃卡片（项目 / 类型标签 + 日期、赛事名称、地点、备注），卡片右侧用超大号淡色数字（紫色）作背景展示第几场执裁（取序号 `no`）；**只保留赛事基本信息**（第几次执裁、赛事名称、比赛日期、起跑时间、比赛项目单选、省份 / 城市单选、赛事类型多选、备注），不含成绩与参赛相关字段（无完赛成绩 / 排名 / 人数 / 参赛号 / 跑鞋 / 起终点 / 酒店 / 领物点）；空状态引导添加；点击卡片或新增按钮进入编辑页，长按卡片确认删除；也可在比赛凭证页点「添加到执裁记录」从比赛助手直接复用赛事基本信息生成；按比赛日期倒序排列（同日按序号倒序）；默认在「全部功能 → 跑步工具」分组，可在管理页加入抽屉；已接入云同步（`referee_records`） |
| 比赛详情（参赛凭证） | `/raceDetail` | **比赛助手与参赛记录共用**的机票 / 登机牌式详情页：顶部橙色票面区展示赛事名称与「起点 → 终点」航线（起终点同时存在时），票面卡片含状态/场次/项目/级别标签、起跑时间 + 完赛成绩（或倒计时）、撕票虚线 + 侧边半圆缺口、条码与编号；**两边数据自动合并**（比赛助手按名称 + 日期匹配参赛记录，反之亦然）：排名与人数合并成「完赛比例」进度条 + 「排名 ÷ 完赛人数/项目人数/总人数」口径说明，其余人数、参赛号、地点、全马个数、跑鞋、酒店、领物点、报名截止（含距报名截止提示）、抽签时间、备注成对排布，空字段不显示；底部主按钮按入口编辑「赛事」或「参赛记录」（两边都有时提供切换编辑的另一入口）；删除按钮前提供「添加到参赛记录」「添加到执裁记录」文字按钮（比赛助手的赛事尚未加入对应记录时显示），点击后复用比赛助手里填的赛事名称 / 日期 / 起跑时间 / 比赛项目 / 赛事类型（参赛记录另带号码、起终点、酒店、领物点）直接加入对应记录，加入后按钮自动隐藏；删除只删当前主体、保留另一条；日/夜主题自适应 |
| 配速工具 | `/pace` | 两个 Tab：**配速计算**（全马/半马/10公里/5公里/自定义距离；完赛时间 ↔ 配速 ↔ 时速三向联动；4:00/3:30/3:00/2:30 快捷目标）；**配速员分段**（全马/半马、完赛时间、起跑时间 → 平均配速 + 每公里累计用时 + 预计到达时刻，5km 加粗、终点行高亮） |
| 田协等级 | `/rank` | 内置中国田协大众选手等级标准（马拉松/半程马拉松/10公里/5公里 × 男/女 × 8 个年龄组）；输入年龄与完赛时间给出 精英级 / 一级 / 二级 / 未达标 及三档标准线 |
| 参赛清单 | `/checklist` | 默认 6 大分类 65 项参赛物品；勾选、新增/编辑/删除、拖动排序（含跨分类拖动）、全部展开/收起、全部取消勾选（列表底部）；标题栏随列表滚动，无顶部进度概览与恢复默认；编辑模式开关 |
| 小西语录 | `/quotes` | 语录增删（带日期）；仪表盘页脚随机展示一条 |
| 课程表 | `/timeTable` | **可编辑**周课表：周一~周五（5 列）× 默认 8 节；顶部摘要条与整个课表网格都用 `GlassPanel` 液态玻璃卡片（浅色为透明白底，不再发灰发暗）；点击左侧节次修改上课时间，点击格子编辑班级/老师/地点（可清空）；当前正在上课的节次自动淡红高亮；数据自动持久化 |
| 尺子 | `/ruler` | 按屏幕**真实物理 DPI** 换算的 `cm` / `inch` 双刻度尺（`CustomPainter` 绘制）；右下角校准按钮可对照真实尺子微调（倍率存 `rulerScaleFactor`） |
| 设置 | `/settings` | 昵称修改、**云端同步入口**、**自动切换黑夜模式（真正跟随系统）**、手动黑夜模式、**字体三档（小 0.88× / 中 1.00× / 大 1.16×，全局生效）**、**导出全部数据为 Markdown（可选保存文件夹，各分类一个 .md）**、系统管理、关于 |
| 云端同步 | `/cloud` | 注册 / 登录 / 登出（登录态本地持久化，重启免登录）；展示同步状态、待同步条数、上次同步时间；手动「立即同步」、自动同步开关、**清理云端孤儿图片**；账号冲突时按记录最后修改时间 LWW 合并；图片笔记连原图一起同步（Cloudflare R2，单张 ≤ 10MB）；换账号需确认清空本机数据。服务端代码在 `cloudflare/`，部署见 `docs/cloud-sync.md` |
| 关于 | `/about` | 版本号、检查更新（读取 GitHub Releases 最新版本，可下载 APK 并调起系统安装器自动更新，下载中显示进度/支持取消，自动处理「安装未知应用」授权）；**连点 logo 7 次** 可进入隐藏的 `/manage` 管理页 |
| 全部功能 | `/grid` | 功能宫格聚合入口：**按自定义分组与排序展示全部 18 个页面**（默认「记录与效率 / 跑步工具 / 更多」三组；空分组不显示）；右上角按钮直达自定义菜单 |
| 自定义菜单 | `/pageMenu`、`/pageGroup` | **抽屉栏 Tab**：开关每个页面是否显示 + 拖动右侧手柄排序（「全部功能」「反馈」固定在抽屉底部）；**全部功能 Tab**：分组拖动排序、新建 / 重命名 / 删除分组（删除时组内页面并入剩余第一个分组），点进分组可拖动组内页面排序、添加页面（从其他分组移入）、移到其他分组；配置存 `page_menu_v1`（JSON 字符串）并随云端同步；入口：抽屉顶部调节按钮、设置 → 自定义菜单、全部功能右上角 |
| 欢迎页 | `/welcome` | 首次运行 / 新构建号首次启动时展示，写入默认配置与示例数据（仅当本地无赛事/无笔记时） |
| 404 | `/notFound` | 未知路由兜底 |

其他细节：

- **主题**：日间 / 夜间双主题（`lib/theme/theme.dart` + 统一调色板 `lib/theme/app_colors.dart`）；设置页可选「跟随系统」或手动切换，通过 `themeMode` 生效。
- **字体**：内置 `霞鹜文楷`、`字语相思体`、`干就完事了`、`方正大标宋`、`DigitalNumbers`；设置页字体档位通过 `MediaQuery.textScaler` 全局缩放。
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
| 系统能力 | `path_provider`、`package_info_plus`、`image_picker`、`flutter_email_sender`、`feedback`、`uuid` | 路径、版本、选图、邮件反馈 |
| 国际化 | `flutter_localizations` + 自定义 `Messages` | 默认 `zh_CN`，回退 `en_US` |
| 云端同步（可选） | Cloudflare Workers + D1 + R2 | Worker 零第三方依赖（`cloudflare/src/index.js`），PBKDF2-SHA256 密码哈希、HS256 JWT（30 天）、增量同步 / LWW 冲突 / 软删除；图片附件存 R2（`u/<userId>/<name>`，单张 ≤ 10MB）；Flutter 端用 `dart:io HttpClient`，不新增依赖；免费套餐即可 |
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
│   │   ├── settings_controller.dart # 昵称、版本号等全局响应式状态
│   │   ├── health_controller.dart   # 体重/锻炼/饮食本地 JSON 存储与 CRUD
│   │   ├── quote_controller.dart    # 小西语录
│   │   ├── kit_controller.dart      # 参赛清单
│   │   ├── timetable_controller.dart# 可编辑课程表
│   │   ├── race_extra_controller.dart # 赛事扩展字段（状态/类型/抽签）
│   │   ├── race_record_controller.dart # 参赛记录（本地 JSON 存储、已完赛自动添加/去重）
│   │   ├── page_menu_controller.dart # 页面注册表 kAppPages + 抽屉显示/排序 + 全部功能分组/排序（page_menu_v1）
│   │   └── font_scale_controller.dart # 全局字体档位
│   ├── models/
│   │   ├── database.dart            # Isar 封装 + 响应式列表 + 全部 CRUD（Note / Marathon）
│   │   ├── note.dart / note.g.dart  # 笔记/待办模型（Isar collection，.g.dart 为生成文件）
│   │   ├── marathon.dart / marathon.g.dart  # 马拉松赛事模型
│   │   ├── health_models.dart       # WeightRecord / ExerciseRecord / DietRecord
│   │   ├── kit_data.dart            # 参赛清单模型 + 默认 6 类 65 项种子
│   │   ├── timetable_models.dart    # 课表模型
│   │   ├── race_extra.dart          # RaceExtra + 11 种状态 / 类型常量与映射函数
│   │   ├── race_record.dart         # RaceRecord 参赛记录模型 + 项目/省份/城市单选项/赛事类型多选项 + 完赛比例算法
│   │   ├── race_record_seed.dart    # 参赛记录 66 场种子数据（来自用户表格）
│   │   ├── rank_standard.dart       # 田协大众等级标准数据与评定（纯 Dart）
│   ├── pages/
│   │   ├── home_pager_page.dart     # 主页容器（仪表盘 / 日记 / 健康记录 横向滑动 + 共用抽屉）
│   │   ├── dashboard_page.dart      # 首页（赛事 / 健康概览 / 待办 / 笔记 / 快捷输入 / 语录页脚）
│   │   ├── welcome_page.dart        # 首次运行欢迎页 & 示例数据初始化
│   │   ├── note_page.dart           # 笔记列表
│   │   ├── notePage/                # 笔记新建/编辑/详情/工具栏
│   │   ├── todo_page.dart           # 待办
│   │   ├── timeline_page.dart       # 日记时间线
│   │   ├── health_page.dart         # 健康记录（3 Tab）
│   │   ├── healthPage/              # weight_tab / exercise_tab / diet_tab
│   │   ├── race_assistant_page.dart # 比赛助手（列表+月历）
│   │   ├── raceAssistantPage/race_detail_page.dart # 比赛详情（比赛助手+参赛记录共用，机票式票面）
│   │   ├── raceEditPage/race_edit_page.dart # 赛事新建/编辑表单
│   │   ├── race_record_page.dart    # 参赛记录列表（按比赛日期倒序，玻璃卡片）
│   │   ├── raceRecordPage/race_record_edit_page.dart   # 参赛记录新建/编辑（单选/多选表单）
│   │   ├── referee_record_page.dart # 执裁记录列表（按比赛日期倒序，玻璃卡片 + 大号场次数字）
│   │   ├── refereeRecordPage/referee_record_edit_page.dart # 执裁记录新建/编辑（仅赛事基本信息）
│   │   ├── pace_calculate_page.dart # 配速工具（计算器 + 配速员分段）
│   │   ├── rank_page.dart           # 田协大众等级标准
│   │   ├── checklist_page.dart      # 参赛清单
│   │   ├── quotes_page.dart         # 小西语录
│   │   ├── timetable_page.dart      # 可编辑课程表
│   │   ├── ruler_page.dart          # 尺子
│   │   ├── rulerPage/               # display_metrics.dart（读取真实 DPI）
│   │   ├── grid_page.dart           # 全部功能宫格（按自定义分组与排序渲染）
│   │   ├── page_menu_page.dart      # 自定义菜单（抽屉栏显示/排序 + 全部功能分组管理）
│   │   ├── page_group_edit_page.dart # 分组编辑（组内页面排序、添加/移动、重命名、删除分组）
│   │   ├── settings_page.dart       # 设置页
│   │   ├── manage_page.dart         # 隐藏管理页（系统管理/测试用：本地版本号、设备 UUID 查看与复制等）
│   │   ├── about_page.dart          # 关于 / 检查更新
│   │   ├── cloud_sync_page.dart     # 云端同步页（登录/注册/登出、同步状态与手动同步）
│   │   └── unknown_route_page.dart  # 404
│   ├── services/
│   │   ├── update_service.dart      # 检查更新：GitHub Releases 查询/版本比较/APK 下载/调起安装
│   │   └── cloud/                   # 云端同步接入层
│   │       ├── cloud_config.dart      # Worker 地址 baseUrl、超时、集合名（部署后改这里）
│   │       ├── cloud_models.dart      # CloudUser / CloudChange / SyncResponse 等模型
│   │       ├── cloud_api.dart         # HTTP 客户端：注册/登录/同步/记录 CRUD/图片附件上传下载
│   │       ├── cloud_auth_service.dart# 登录态管理（GetStorage 持久化）
│   │       ├── cloud_adapters.dart    # 本地数据（Isar/GetStorage）↔ 云端记录 适配与映射（含图片附件）
│   │       └── cloud_sync_service.dart# 同步引擎：快照差分、增量拉取、冲突合并、离线重试
│   ├── components/                  # 自定义 UI 组件（MyAppBar、MyLineChart、MyInputField、MySectionCard…）
│   ├── theme/app_colors.dart        # 统一调色板：8 个标准色系（AppAccent）+ 语义取色函数
│   ├── theme/theme.dart             # lightMode / darkMode（全部取色自 app_colors.dart）
│   ├── theme/glass.dart             # 液态玻璃组件层（GlassPanel / GlassBar / GlassAlertDialog…）
│   └── tools/
│       ├── tools.dart               # 日期、倒计时、UUID、图片落盘等
│       └── pace_math.dart           # 配速/分段纯计算函数（可单测）
├── assets/
│   ├── fonts/                       # 5 个自定义字体
│   ├── images/                      # logo、头像、about 图、尺子图等
│   └── weatherAnimation/            # Lottie 天气动画 JSON（预留）
├── cloudflare/                      # 云端同步服务端（Cloudflare Workers + D1 + R2，免费套餐）
│   ├── schema.sql                   # D1 建表 SQL（users / user_seq / records + 索引）
│   ├── src/index.js                 # Worker 完整代码（鉴权、同步、记录 CRUD、图片附件、数据隔离）
│   ├── wrangler.toml                # Worker 配置（部署前填 database_id；已含 R2 绑定 BUCKET）
│   ├── package.json / .dev.vars.example / .gitignore
│   └── test/worker.test.mjs         # 零依赖端到端测试（Node 22 内置 node:sqlite 模拟 D1）
├── docs/cloud-sync.md               # 云端同步部署步骤、接口说明、安全注意事项
├── test/                            # 单元/组件测试（配速、田协等级、Markdown、分页、更新摘要、同步分批等）
├── android/ ios/ web/ ...           # 各平台工程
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
 ├─ Get.put 全局 Controller：FontScale / Health / Quote / Kit / Timetable / RaceExtra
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

`/welcome` 点击「进入程序」会写入默认配置：`isFirstRun = false`、`version = 240704`、`buildNumber = 13`、`buildName = 0.1.3`，初始化 `userName = Guest`、`uuid`、`autoDarkMode = true`、`isDarkMode = false`；仅当本地没有任何赛事/笔记时写入示例数据。

### 2. 数据层（`lib/models/database.dart`）

`Database` 继承 `GetxController`，通过 `ControllerBind` 以 `Get.lazyPut` 注入；`static late Isar isar` 全局单例。所有可观察列表都是 `[...].obs`，页面通过 `Obx` 或 `GetBuilder<Database>` 订阅刷新。

- **`Note`**：`id`（自增）、`text`、`createdTime`、`lastEditedTime`、`cabId`、`isLiked`、`images`（图片附件路径）；`cabId` / `createdTime` / `lastEditedTime` 已建 Isar 索引
- **`Marathon`**：`id`（自增）、`name`、`time`、`start`、`finish`、`hotel`、`packet`、`bibNumber`、`isChosen`；`time` / `isChosen` 已建 Isar 索引（索引变更已用旧库数据实测：可自动迁移，数据不丢）

#### `Note.cabId` 分类约定（重要）

| `cabId` | 含义 | 备注 |
| --- | --- | --- |
| `0` | 未完成待办 | 新建待办默认值 |
| `1` | 已完成待办 | 待办勾选即 `0 ↔ 1` 切换 |
| `8` | 图片记录 | `text` 存应用文档目录下的图片路径；笔记列表与时间线都会展示 |
| `10` | 日记 | 时间线底部输入生成 |
| `250` | 普通笔记 | `addNote()` 默认值 |
| `255` | 置顶笔记 | 设置后笔记列表按 `cabId` 降序让置顶靠前 |

对应的查询规则：

- `currentNotes`：普通笔记/置顶笔记（`cabId > 249`，置顶优先、创建时间倒序）+ 图片笔记（`cabId = 8`，创建时间倒序），每页 20 条；`hasMoreNotes` 表示还有下一页，`loadMoreNotes()` 追加一页 → 笔记页
- `todos`：`cabId < 2`，按 `cabId`、`lastEditedTime` 降序，每页 20 条；`hasMoreTodos` + `loadMoreTodos()` 追加一页 → 待办页
- `lastNotes` / `lastTodos`：最近 5 条笔记 / 3 条待办 → 首页
- `allNotes`：全部记录按创建时间倒序最多 50 条（遗留字段，当前页面未使用）
- `dayNotes` / `dayNotesTotal`：日记页当前选中日期的记录，按创建时间倒序每页 20 条；`hasMoreDayNotes` + `loadMoreDayNotes()` 追加更早的记录，`dayNotesTotal` 为当天总条数（顶部「共 N 条」用）
- `rawMarathons`：全部赛事按时间升序（不筛选）→ 新版比赛助手（列表视图在前端分页展示，每页 20 条；日历视图、详情页使用全量）
- `stillMarathons`：未过期最近 3 条 → 首页倒计时

#### `Marathon.isChosen` 与 11 种比赛状态

Isar 的 `Marathon` 模型字段保持不变（避免手改生成代码），赛事的扩展信息（比赛类型 `events`、状态 `raceStatus`、抽签日期/时间、报名截止日期/时间 `signupDeadlineDate` / `signupDeadlineTime`）按赛事 id 存在 `GetStorage` 的 `race_extras` 中，由 `RaceExtraController` 合并读取。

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
| `health_weights` / `health_exercises` / `health_diets` | `HealthController` | 体重（斤，date 唯一；旧版 <100 的公斤数值读取时自动换算为斤）、锻炼（6 项指标 + note + `logs` 逐项记录）、饮食（三餐饱腹度 0-10 + `breakfastFood/lunchFood/dinnerFood` 食物内容 + `breakfastKcal/lunchKcal/dinnerKcal` AI 热量，设备之间随云同步） |
| `quotes_list` | `QuoteController` | 语录列表；首次为空时写入 5 条默认语录 |
| `kit_panels` | `KitController` | 参赛清单分类与物品（首次为空时写入 6 类 65 项种子） |
| `timetable_v1` | `TimetableController` | 课表：days（周一~周五）、periods（节次+时间）、cells（`"节次_星期"` → 班级/老师/地点） |
| `race_extras` | `RaceExtraController` | 赛事 id → `{events, raceStatus, lotteryDate, lotteryTime}` |
| `race_records` | `RaceRecordController` | 参赛记录列表（按比赛日期倒序，同日按 `no` 倒序）；首次无数据时写入 66 场种子；字段与 `RaceRecord.toJson()` 一致；已接入云同步 |
| `referee_records` | `RefereeRecordController` | 执裁记录列表（按比赛日期倒序，同日按 `no` 倒序）；字段与 `RefereeRecord.toJson()` 一致（id / no / name / date / startTime / event / province / city / note / raceTypes）；已接入云同步 |
| `font_level` | `FontScaleController` | `small` / `medium` / `large` |
| `page_menu_v1` | `PageMenuController` | 抽屉栏每个页面的显示开关与顺序、全部功能的分组与组内页面顺序（JSON 字符串；缺省/旧数据自动与 `kAppPages` 对齐，新页面归入「更多」） |
| `rulerScaleFactor` | 尺子页 | 尺子刻度校准倍率（默认 `1.0`，范围 `0.85`–`1.15`） |
| `autoDarkMode` / `isDarkMode` / `userName` / `uuid` 等 | 设置页 / 抽屉 | 主题与个人配置 |

> 新增同类功能可仿照 `HealthController`：定义带 `toJson/fromJson` 的模型 + `RxList` + `_load/_persist`，在 `main()` 里 `Get.put` 注册即可。

### 3.1 导出全部数据为 Markdown

设置页「导出全部数据（Markdown）」调用 `lib/tools/markdown_exporter.dart`，把本地数据按分类写成独立 `.md` 文件：

| 文件 | 数据来源 |
| --- | --- |
| `待办.md` / `笔记.md` / `日记.md` / `图片记录.md` | Isar `Note`（按 `cabId` 分组） |
| `马拉松赛事.md` | Isar `Marathon` + `RaceExtraController` 扩展信息（类型/状态/抽签） |
| `体重记录.md` / `锻炼记录.md` / `饮食记录.md` | `HealthController` |
| `参赛清单.md` | `KitController` |
| `小西语录.md` | `QuoteController` |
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

- `theme/theme.dart` 导出 `lightMode`、`darkMode`；页面语义文字色用 `Theme.of(context).colorScheme.inversePrimary / tertiary`（或 `appInk(context)` / `appSub(context)`），改主题角色映射优先改 `theme.dart`，改具体色值只改 `theme/app_colors.dart`。
- 新增界面不要再写新的 hex：一律从 `theme/app_colors.dart` 的 8 个标准色系取色（规则见下文「统一调色板」）。
- 字体档位由 `FontScaleController` + `GetMaterialApp.builder` 里的 `MediaQuery(textScaler)` 实现，设置页切换后全应用即时生效并持久化。
- 主题模式由 `themeMode` 控制：自动模式 = `ThemeMode.system`；手动模式 = 浅色/深色。

### 6. 云端同步（可选，Cloudflare Workers + D1 + R2）

不登录时 App 完全是本地应用；Worker 已部署在 `https://cabbbage-sync.ixxj.com`（`cloud_config.dart` 的 `baseUrl` 已填好），在「设置 → 云端同步」注册 / 登录即可跨设备同步。重新部署步骤、接口表、安全注意事项见 **[docs/cloud-sync.md](docs/cloud-sync.md)**。

- **服务端**（`cloudflare/`）：`schema.sql` 三张表（`users` / `user_seq` / `records`），`src/index.js` 提供 `/api/auth/register`、`/api/auth/login`、`/api/auth/logout`、`/api/account/delete`（校验密码后注销账号并清空云端记录与 R2 附件）、`/api/me`、`/api/sync`、`/api/records` CRUD 与 `/api/files`（列表）及 `/api/files/:name`（PUT / GET / HEAD / DELETE）图片附件；密码 PBKDF2-SHA256（100,000 次迭代 + 随机盐，注册至少 8 位），token 为 HS256 JWT（30 天）；登录 / 注册 / 注销带频率限制（单 isolate 内存滑窗）；图片附件仅允许 jpeg/png/gif/webp/bmp/heic/heif 且每账号总容量 ≤ 500MB；**所有 SQL 都以 `user_id = ?` 过滤，`user_id` 只来自 token 校验结果**，R2 对象 key 固定 `u/<userId>/<name>`；冲突按 `updatedAt` Last-Write-Wins，删除写墓碑。
- **客户端**（`lib/services/cloud/`）：`CloudAuthService` 负责登录态（GetStorage 持久化，重启免登录）；`CloudSyncService` 负责同步：本地当前数据 vs「影子状态」做差分 → 分批推送（每批 ≤ 20 条）+ 按 `cursor` 增量拉取 → `CloudAdapters` 写回 Isar / GetStorage 并调用各 Controller 的 `reload()` 刷新界面。
- **图片附件（R2）**：图片记录（`Note.cabId = 8`）云端记录里 `text` 存 R2 文件名（不是本机绝对路径，保证跨设备一致）；同步时先把本地尚未上传的图片（≤ 10MB，`image/*`）`PUT /api/files/:name` 到 R2 再推记录；拉到图片记录而本机没有文件时自动 `GET /api/files/:name` 下载到 `note_images/` 并更新 `Note.text` 为本机路径；删除图片笔记被服务端接受后顺手 `DELETE /api/files/:name`。服务端未绑定 R2（501）时自动降级为只同步文字并在同步页提示。
- **清理云端孤儿图片**：同步页手动按钮（确认后执行）：先同步一次拉全图片笔记，再用 `GET /api/files` 列出自己 R2 前缀下的文件，删除未被任何图片笔记引用且上传超过 24 小时的文件（上传时间未知的不删，本机图片不动）。
- **离线与重试**：本地读写永远不依赖网络；网络异常 / 5xx 时按 10s、30s、1m、3m、5m 退避重试，回前台与每 45 秒也会自动同步（同步页可关自动同步或手动立即同步）。
- **账号切换**：本机数据首次绑定账号后记录 `cloud_owner_uid`；登录其他账号会弹窗确认「清空本机数据并以新账号云端为准」，首轮只拉取不上传，避免串号。新设备 / 重装后首次登录已有账号时会先探测云端：云端为空则上传本机数据；云端已有数据则先拉取云端，语录 / 清单 / 课表以云端为准，不重复上传默认种子。
- **同步范围**：笔记 / 待办 / 日记 / 图片记录（含图片附件）、马拉松赛事及扩展状态、参赛记录、执裁记录、体重 / 锻炼 / 饮食、语录、参赛清单、课程表、`userName` / `font_level` / `rulerScaleFactor` / `autoDarkMode` / `isDarkMode` / `page_menu_v1`；**不同步** `uuid` / 版本号等设备信息。
- **集合与 record_id 映射**：`notes`、`marathons` 用本地 id → 云端 uuid 映射（`cloud_map_notes` / `cloud_map_marathons`）；`race_extras` 按赛事云端 uuid；`race_records` / `referee_records` 用记录自身的 `id`（参赛记录种子固定为 `rr_seed_001`–`rr_seed_066`，多设备不重复）；`health_*` 用日期；`quotes` / `kit_panels` 用条目 id；`timetable` 固定 `default`；`settings` 用设置 key（服务端数据写回本地时有白名单校验）；图片附件用 R2 文件名（本地 `cloud_image_paths` 记录映射、`cloud_uploaded_images` 记录已上传）。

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

> `note.g.dart` 与 `marathon.g.dart` 是生成文件，不要手改；改字段请改 `note.dart` / `marathon.dart` 后重新生成。新增健康/清单/语录/课表等功能无需跑 `build_runner`。

### 测试

```bash
flutter test
```

`test/` 下 47 项测试覆盖配速换算、配速员分段表、田协等级边界、Markdown 渲染、列表分页、更新说明排版与安装包摘要解析、云同步推送分批、统一调色板对比度守护（`color_palette_test.dart`）等；Worker 端测试见 `cloudflare/test/worker.test.mjs`（`cd cloudflare && node --test test/*.test.mjs`）。

### 统一调色板（界面配色规范）

全 App 的界面颜色统一由 **`lib/theme/app_colors.dart`** 定义，每个色系只有一个标准色（`AppAccent`），页面 / 组件不再各自写近似 hex，也不再使用 Material 自带色阶（`Colors.lightGreen.shade300` 这类写法已全部清理）。

| 色系 | 标准色 `base` | 日间文字色 `light` | 夜间文字色 `dark` | 主要用途 |
| --- | --- | --- | --- | --- |
| `kAccentGreen` 品牌绿 | `#08C160` | `#14804A` | `#4FE39B` | 主操作、健康记录、参赛清单、课程表、通用选中态 |
| `kAccentBlue` 蓝 | `#4A90E2` | `#2563B8` | `#8CC1FF` | 待办、日记时间线、步数 / 深蹲 / 早餐等数据项 |
| `kAccentPurple` 紫 | `#8E7CF0` | `#5B4AD9` | `#B9AEFF` | 笔记模块、Markdown 引用、排卵期 |
| `kAccentOrange` 橙 | `#E07A3F` | `#B0551F` | `#F5A36B` | 比赛助手（马拉松）、跑步、晚餐 |
| `kAccentAmber` 琥珀 | `#F0A44A` | `#9A6210` | `#F7BE74` | 快捷记录、喝酒记录、饮食 / 评分 / 星级 |
| `kAccentPink` 粉 | `#E45C86` | `#B02E5A` | `#F58FB2` | 性生活记录、图片入口、Markdown 行内代码 |
| `kAccentRed` 红 | `#E05252` | `#B62D2D` | `#F58F8F` | 删除 / 错误 / 经期 / 体重上升 |
| `kAccentGrey` 灰 | `#9AA0A6` | `#5F656B` | `#B4BAC0` | 未达标等中性强调、次要标签 |

取色约定（改界面时照这个来）：

- **文字 / 图标 / 曲线**：`accent.ink(context)` —— 日间自动取 `light`（加深）、夜间自动取 `dark`（提亮），两种主题下对背景对比度均 ≥ 4.5:1；不要直接拿 `base` 当文字色。
- **实心填充（主按钮、选中块、徽标）**：底色 `accent.fill(context)` + 前景 `accent.on(context)`（日间深色底配白字、夜间标准色底配深色字）；`kAccentOnDark = #0B1A11`。
- **浅色底（选中态背景、胶囊标签）**：`accent.tint(context)`（日间 10% / 夜间 18%，可调）；**表格里的小色点 / 装饰图形** 用 `accent.base`。
- **中性色**：主要文字 `appInk(context)`、次要文字 `appSub(context)`、卡片半透明底 `appSurface(context)`、内嵌底 `appInset(context)`、分割线 `appLine(context)`、危险色 `appDanger(context)`。
- `theme.dart` 的 `colorScheme` 映射：`inversePrimary` = 主要文字、`tertiary` = 次要文字、`focusColor` = 主强调色（输入框聚焦 / 选中胶囊）、`error` = 危险色。
- 分享笔记的图片模板（`note_share_templates.dart`）保留各自的画报配色（属于导出素材而非界面 chrome），不参与统一调色。

历史遗留的散色已收拢：绿色从 6 种（`#08C160` / `#3CB371` / `#8BC34A` / `#A8D86B` / `#4E7D22` / `Colors.lightGreen.*`）收敛为 1 个色系；橙色 / 琥珀 / 蓝 / 紫 / 粉 / 红各自也只保留 1 个色系；`my_drawer.dart` 的一整排 Material 随机色改为按模块取色（工具类入口用中性灰）；`my_card.dart`、`about_page.dart`、`unknown_route_page.dart`、`welcome_page.dart`、`main.dart` 错误页等残留的 `Colors.lightGreen` / `Colors.grey.shade300` 等全部替换。

`test/color_palette_test.dart` 会校验 8 个色系的 `light` / `dark` / `on` 组合对比度均 ≥ 4.5:1，防止后续改色把可读性改坏。

### 界面交互与无障碍约定

逐页检查界面代码后统一的交互规范（新增/改页面时照做）：

| 约定 | 说明 / 对应封装 |
| --- | --- |
| 可点必有反馈 | 用 `Material + InkWell` 或标准按钮；不要用裸 `GestureDetector + Container` 做按钮（无按压反馈）。自定义可选胶囊统一用 `MyChoiceChip`（40dp 高、选中态 `fill/on`、读屏「按钮 + 已选中」）。 |
| 触控区 ≥ 40dp | 小圆按钮 / 删除按钮 / 步进器统一 40dp（`AppDeleteButton` 默认 40）；`MySettingsTile` 整行 ≥ 48dp；主要按钮 44–48dp（`MyButton` 48、`MyChoiceChip` 40、`NoteSavePill` 36+）。 |
| 危险操作统一红色 | 删除 / 清空 / 注销 / 切换账号的确认按钮统一 `appDanger(context)`，避免和「取消」长得一样。 |
| 不写说明文字 | 界面只保留标题、当前值和控件本身：设置项 / 列表项不加副标题或解释灰字，页面内不放操作引导（如「可多选」「点击搜索或添加人名」），输入框不设 `hintText` / 占位提示；`MyInputField` 已移除 `hint` 参数，`MyTextField` / `MyInputTextField` / `MyTextFieldWithLabel` 已移除 `hintText`。 |
| 空状态可操作 | 列表空状态用 `EmptyListView`（图标 + 提示 + 「点击添加一条」44dp 按钮），不再是一行没点击区的小字。 |
| 不止一种操作入口 | 待办除左滑删除外，长按弹出「编辑 / 删除」玻璃操作面板；图片缩略图右上角移除按钮命中区 36dp 并带「移除图片」语义。 |
| 主页横向滑动 | `/dashboard` 为 `HomePagerPage` 容器：三页顺序 仪表盘 → 日记 → 健康记录，三页之间可左右滑动切换；健康记录页内 4 个 Tab 的 `TabBarView` 使用 `NeverScrollableScrollPhysics`，只允许点击顶部 Tab 切换；键盘弹出（`viewInsets.bottom > 0`）时锁住翻页；系统返回在非第 0 页先回仪表盘；抽屉里的「仪表盘」在容器内切回第 0 页（日记 / 健康记录页点击也能回到仪表盘）。嵌入页通过 `embedded: true` + `onMenu` 把导航栏左侧改为 `GlassMenuButton`（`MyAppBar` 的返回键保持不变，独立路由 `/timeline`、`/health` 行为不变）。 |
| 语义与状态 | 日历日期块、模板缩略图、健康日期条 / 分段切换、宫格入口、设置项等都给读屏补了 `Semantics(button / selected / label)`，选中态不只靠颜色。 |
| 对比度 | 实心强调底上的前景统一走 `accent.on(context)`（如分享页保存按钮的进度圈、时间线发送按钮、尺子页校准按钮）；错误提示统一 `appDanger(context)`。 |
| 避免遮挡 | 笔记列表底部留白 92dp，避免最后一条 / 语录被悬浮按钮遮住；设置项 trailing 长文本限宽省略，避免挤压标题。 |

### 液态玻璃视觉（Liquid Glass）

全 App 统一走 `lib/theme/glass.dart` 这一层玻璃组件，页面/组件里不再自己拼毛玻璃参数：

| 玻璃组件 | 作用 | 替代 |
| --- | --- | --- |
| `GlassWallpaper` / `GlassBackdrop` | 全屏柔和光斑渐变壁纸（日间浅绿/天蓝/暖黄，夜间深色），给玻璃提供可折射的底色；在 `main.dart` 的 `MaterialApp.builder` 里用 `GlassBackdrop` 包住整棵树 | 纯色 Scaffold 底 |
| `GlassPanel` | 玻璃卡片 / 面板（底层 `GlassContainer` + `LiquidRoundedSuperellipse` 圆角） | 纯色 `Container(decoration: …)` |
| `GlassBar` | 顶部玻璃导航栏（底层 `GlassAppBar`，固定毛玻璃） | `AppBar` / `MyAppBar` |
| `GlassBackButton` | 统一左上角返回键：44×44 正圆 `GlassIconButton`（所有页面导航栏 leading 都用它，不再混用裸 `IconButton`） | `IconButton(arrow_back…)` |
| `GlassAlertDialog` | 玻璃弹窗（参数与原 `AlertDialog` 兼容） | `AlertDialog` |
| `showGlassSheet` | 玻璃底部弹窗（含安全区 + 键盘避让） | `Get.bottomSheet` / `showModalBottomSheet` |
| `glassFill` / `glassStroke` | 轻量半透明填充 / 描边色，给日历格子、分段条、输入框等大量重复的小色块用（不跑着色器，省性能） | `colorScheme.primary` / `surface` 纯色底 |
| `glassFlatFill` | 平铺卡片的半透明底色（深色白 10% / 浅色白 58%），给待办、笔记等不用液态玻璃边框的列表卡片用 | `GlassPanel` |

- 启动入口：`main.dart` 用 `LiquidGlassWidgets.wrap(theme: appGlassTheme, adaptiveQuality: true, adaptiveConfig: GlassAdaptiveScopeConfig(minQuality: GlassQuality.standard), brightnessResolver: Theme.maybeBrightnessOf, child: …)` 开启，全局主题 `lib/theme/theme.dart` 把 Scaffold / AppBar / Drawer 底色都设为透明，让壁纸透出来。质量下限锁在 `standard`，避免性能一般的机型被自适应降到 `minimal` 后玻璃只剩一层纯色底。
- 全局玻璃主题 `appGlassTheme`（定义在 `lib/theme/glass.dart`，基于官方 ios27 预设微调）：白天/夜间都保留明显液态玻璃质感 —— 玻璃底色约 60% 透明度（日间透明白 `0x9EF8FAFC`、夜间深墨灰 `0x991B1E24`），能透出壁纸光斑；`thickness: 32` + `refractiveIndex: 1.24` + `edgeAbsorption` 恢复边缘折光带；`rimLight`（0.9 / 1.0）+ `fresnelStrength`（0.35 / 0.4）做通透亮边，`rimShade` 只留很淡的暗边（0.22 / 0.35）避免旧版左右两条深色竖线；浅色壁纸光斑（绿 / 蓝 / 暖橙 / 黄绿 + 少量粉紫）比旧版更饱和、更大，给玻璃提供可折射的底色层次。
- 课程表网格用 `GlassPanel` + 透明白底；单元格只叠半透明高亮（今天淡绿、当前节淡橙、表头/时间列极淡灰），不再叠在 4.5% 黑底上，浅色模式表格不再发灰发暗。
- 浅色 `glassFill` / `glassStroke` 仍为极淡中性灰（黑 4.5% / 7%），用在卡片内的输入框、小色块上。
- 按钮形状：`GlassButton.custom` 不传 `shape` 时默认是 `LiquidOval`（正椭圆），宽按钮会被拉成扁椭圆，所以 `MyButton` 统一显式指定超椭圆胶囊 `LiquidRoundedSuperellipse(borderRadius: 1000)`；FAB / 圆形图标按钮保持 1:1 正方形 + `LiquidOval`（正圆）。
- 依赖：`liquid_glass_widgets: ^1.33.0`（要求 **Flutter ≥ 3.41**；Flutter 官方 `flutter/packages` 的 `liquid_glass` 分支（`cupertino_ui` 包内）尚未发布到 pub.dev，社区包是目前可用的事实标准）。
- 工具链：已从 Flutter 3.24.5 升级到 **Flutter 3.50.4（Dart 3.14.4）**，配套 Gradle 9.5 / AGP 9.3.1 / Kotlin 2.4.20 / compileSdk 36（Android SDK 新增 `platforms;android-36`、`build-tools;36.0.0`）；旧 SDK 保留在 `~/development/flutter-3.24.5-old`。
- 本机构建需带国内镜像环境变量（`~/.gradle/init.gradle` 里也配了阿里云 Maven 镜像）：

```bash
export ANDROID_HOME=~/development/android-sdk
export JAVA_HOME=~/development/jdk17/jdk-17.0.21.1+2/Contents/Home
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export PATH="$HOME/development/flutter/bin:$PATH"
```

### 构建

```bash
# Android（版本号规则：两位年份.月日.时分，如 26.1226.2205）
flutter build apk --release --target-platform android-arm64 --build-name="26.1226.2205" --build-number=26122622

# iOS
flutter build ios --release
```

### 发布到 GitHub Releases

1. 构建：`flutter build apk --release --build-name="26.1223.1958" --build-number=26122319`；
2. 产物在 `build/app/outputs/flutter-apk/app-release.apk`，重命名为 `Cabbbage.<version>.apk`；
3. 推送 tag `v<version>` 并在 GitHub 创建 Release，上传上述 APK。

- Release 签名密钥（PKCS12）保存在仓库外 `Desktop/cabbbage_keystore/cabbbage-keystore.jks`（切勿提交），构建前复制到 `android/app/cabbbage-keystore.jks`（已被 `android/.gitignore` 忽略）；签名配置从 `android/key.properties` 读取（同样被忽略，不提交），格式见该文件内注释，缺失时 release 构建会直接报错提示。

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
| 笔记/赛事的 Isar 增删改查、排序、分页数量（`kNotePageSize` / `kTodoPageSize`）与上限 | `lib/models/database.dart` |
| 列表滚动到底部自动加载更多（笔记 / 待办 / 日记 / 马拉松列表都用它） | `lib/components/my_auto_load_more.dart`（页面用 `MyAutoLoadMore` 包裹 `ListView`，并接 `hasMore` 与 `loadMore`） |
| `Note` / `Marathon` 字段 | `lib/models/note.dart`、`marathon.dart` → 重新 `build_runner` |
| 待办交互 | `lib/pages/todo_page.dart`、`lib/components/my_checkbox.dart`、`lib/components/todo_editor_dialog.dart` |
| 笔记编辑菜单 / 自动保存 / 工具栏 | `lib/pages/notePage/edit_note_page.dart`、`new_note_page.dart`、`note_editor.dart` |
| 笔记列表 / 日记里的 Markdown 只读渲染与折叠展开 | `lib/components/my_markdown_text.dart` |
| 体重 / 锻炼 / 饮食 页面与算法 | `lib/pages/healthPage/weight_tab.dart`、`exercise_tab.dart`、`diet_tab.dart`、`lib/controllers/health_controller.dart` |
| 赛事列表/月历/状态颜色 | `lib/pages/race_assistant_page.dart`、`lib/models/race_extra.dart` |
| 赛事新增/编辑表单 | `lib/pages/raceEditPage/race_edit_page.dart` |
| 参赛记录列表 / 详情 / 编辑、完赛比例、已完赛自动添加 | `lib/pages/race_record_page.dart`、`lib/pages/raceRecordPage/`、`lib/models/race_record.dart`、`lib/controllers/race_record_controller.dart`、`lib/models/race_record_seed.dart` |
| 执裁记录列表 / 编辑 | `lib/pages/referee_record_page.dart`、`lib/pages/refereeRecordPage/`、`lib/models/referee_record.dart`、`lib/controllers/referee_record_controller.dart` |
| 配速算法 / 分段表 | `lib/tools/pace_math.dart`、`lib/pages/pace_calculate_page.dart` |
| 田协标准数据 | `lib/models/rank_standard.dart`、`lib/pages/rank_page.dart` |
| 参赛清单默认物品 / 状态 | `lib/models/kit_data.dart`、`lib/controllers/kit_controller.dart`、`lib/pages/checklist_page.dart` |
| 语录默认值与随机显示 | `lib/controllers/quote_controller.dart`、`lib/components/my_footer.dart` |
| 课程表默认时间 / 单元格 / 高亮 | `lib/controllers/timetable_controller.dart`、`lib/pages/timetable_page.dart` |
| 尺子刻度绘制 | `lib/pages/ruler_page.dart` |
| 设置页 / 字体档位 / 主题切换 | `lib/pages/settings_page.dart`、`lib/controllers/font_scale_controller.dart` |
| 新增页面 | `lib/pages/` 新建 + `lib/routes.dart` 注册路由 + 在 `lib/controllers/page_menu_controller.dart` 的 `kAppPages` 加一条（自动进入抽屉自定义、全部功能分组与自定义菜单） |
| 抽屉栏 / 全部功能分组与排序 | `lib/controllers/page_menu_controller.dart`、`lib/pages/page_menu_page.dart`、`lib/pages/page_group_edit_page.dart`、`lib/components/my_drawer.dart`、`lib/pages/grid_page.dart`、`lib/components/my_reorder_tile.dart` |
| 全局配色 / 日夜主题 | `lib/theme/app_colors.dart`（统一调色板）、`lib/theme/theme.dart`（Material 主题映射） |
| 通用组件 | `lib/components/my_*.dart` |
| 日期/倒计时/UUID/图片落盘 | `lib/tools/tools.dart` |
| 版本号与检查更新 | `lib/pages/about_page.dart`（关于页与更新弹窗）、`lib/services/update_service.dart`（GitHub Releases 查询/下载/安装），原生安装通道见 `MainActivity.kt`（`canInstallPackages` / `openInstallPermissionSettings` / `installApk`）、`AndroidManifest.xml` 的 `FileProvider` 与 `REQUEST_INSTALL_PACKAGES`、`res/xml/file_paths.xml` |
| 首次运行初始化数据 | `lib/pages/welcome_page.dart`、`lib/main.dart` 的 `isFirstRun()` |
| 云端同步（Worker 地址、同步范围、登录页） | `lib/services/cloud/cloud_config.dart`（`baseUrl` 与集合名）、`cloud_adapters.dart`（本地 ↔ 云端映射、图片附件上传下载）、`cloud_sync_service.dart`（同步引擎）、`lib/pages/cloud_sync_page.dart`；服务端在 `cloudflare/src/index.js`、`cloudflare/schema.sql`、`cloudflare/wrangler.toml`（含 R2 绑定）；部署文档 `docs/cloud-sync.md` |

### 新增页面模板

1. 在 `lib/pages/` 下创建页面（遵循 `const XxxPage({super.key})` 写法）；
2. 在 `lib/routes.dart` 的 `Routes.pages` 中新增 `GetPage`，通常带上 `binding: ControllerBind()`；
3. 在 `lib/controllers/page_menu_controller.dart` 的 `kAppPages` 注册一条（抽屉栏 / 全部功能 / 自定义菜单共用这一份注册表）；
4. 页内 AppBar 优先用 `MyAppBar(title: '标题')`，并复用 `MySectionCard` / `MyInputField` / `MyLineChart` 保持风格统一。

### 组件命名约定

- 自定义组件统一放在 `lib/components/`，文件名和类名以 `My` 开头（如 `my_app_bar.dart` → `MyAppBar`）；
- 页面私有子组件放在对应 `pages/xxxPage/` 子目录，文件名同样带 `my_` 前缀。

---

## 版本发布清单

版本号规则：统一为「两位年份.月日.时分」三段式（24 小时制），如 `26.1223.1958`；Android `versionCode` 取 `YYMMDDHH`（如 `26122319`，上限 2100000000，可沿用至 2099 年）。

每次发版按顺序检查：

1. `pubspec.yaml`：`version: <YY.MM.DD>+<YYMMDDHH>`（如 `26.12.23+26122319`，仅用于对齐构建号，展示名由 build-name 指定）；
2. `lib/pages/welcome_page.dart`：同步更新 `version`（时分，如 `1958`）、`buildName`（两位年份.月日，如 `26.1223`）、`buildNumber`（如 `26122319`）三个写入值；
3. `lib/main.dart`：`isFirstRun()` 中的 `buildNumber` 阈值（当前 `< 13`）按需调整——调大后老用户升级会再次进入欢迎页；
4. 如有 Isar 模型变更：执行 `build_runner` 并确认旧数据兼容；
5. 构建：`flutter build apk --release --build-name="26.1223.1958" --build-number=26122319`；
6. 关于页「检查更新」直接读取 GitHub 仓库 `lintex/cabbbage` 的最新 Release（`tag_name` 形如 `v26.1223.1958`，安装包取 Release 中的 `.apk` 资产）；**发版时必须创建 Release、打 `v<完整版本号>` tag 并上传 `Cabbbage.<完整版本号>.apk`**，否则客户端检查更新会提示「已是最新版本」或找不到安装包。

---

## 常见问题

**Q：新增的健康/清单/课表/语录/赛事状态等数据存在哪？怎么清空？**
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
A：按 `docs/cloud-sync.md` 部署 `cloudflare/` 里的 Worker（创建 D1 → 导入 `schema.sql` → 创建 R2 桶 `cabbbage-files`（图片附件，可选）→ `wrangler secret put AUTH_SECRET` → `wrangler deploy`），把得到的地址填进 `lib/services/cloud/cloud_config.dart` 的 `baseUrl` 即可。不部署也不影响本地功能。

**Q：多设备/换账号同步会串数据吗？**
A：服务端所有记录以 `(user_id, collection, record_id)` 为主键，`user_id` 只取自 token，接口不会信任请求里的 `user_id`；图片附件在 R2 的 key 固定为 `u/<token 用户 id>/<name>`，同样无法访问别人的文件；同一台设备切换账号时会弹窗确认清空本机数据并以新账号云端为准。

**Q：同步冲突怎么处理？**
A：按记录维度的 Last-Write-Wins：每条记录带最后修改时间 `updatedAt`，服务端只接受不旧于现有版本的写入，被覆盖一方的本地会自动采纳服务端版本。图片笔记的记录和原图附件分开同步：记录按 LWW 合并，附件按同名文件覆盖上传，其它设备同步后自动下载。

**Q：图片同步需要额外开通什么？没开 R2 会怎样？**
A：需要部署时创建一个 R2 桶（`npx wrangler r2 bucket create cabbbage-files`，`wrangler.toml` 已写好绑定）。不开通也能同步文字：文件接口返回 `501 R2_NOT_CONFIGURED`，App 会降级为只同步图片笔记的文件名并在同步页给出「附件提示」，其它数据不受影响。

**Q：删除图片笔记后云端还残留图片文件怎么办？**
A：正常删除会同步删除 R2 附件；若当时离线或删除失败可能留下孤儿文件。在「设置 → 云端同步」点「清理云端孤儿图片」，App 会先同步一次，再删除 R2 上未被任何图片笔记引用且上传超过 24 小时的文件（本机图片不动）。

---

## 已知遗留与待办

- **已清理**：旧版马拉松页面与旧路由（`/newMarathon`、`/editMarathon`、`/marathonDetail`）、`settings_page_bak.dart`、`marathonPage/`、`weather_model.dart`、`assets/weatherAnimation/`、`provider` 依赖均已删除。
- **天气**：顶部标题天气图标走 `WeatherController`（Open-Meteo + IP 定位，可在设置页手动指定城市）。
- **原小程序未迁移**：微信登录、知晓云云同步/上传下载（依赖小程序账号与 BaaS），以及纯占位的 `plan` 训练课表页。
- **云端同步的已知取舍**：图片附件走 R2（单张 ≤ 10MB，≤ 500MB/账号；云端未开通 R2 时降级为只同步文件名，删除笔记时若离线可能留下少量 R2 孤儿文件，可在同步页「清理云端孤儿图片」手动清理）；无邮箱验证 / 找回密码 / 刷新 token；登出默认清本地 token，`POST /api/auth/logout {"all":true}` 才会让该账号所有 token 立即失效；频率限制为单 isolate 内存计数（多实例部署时按实例分别计数）；客户端使用 `dart:io`，不支持 Flutter Web。
- **安全与隐私**：Android 已关闭 `allowBackup` 并禁止云备份/设备迁移；更新包下载会校验大小与 GitHub 提供的 SHA-256（GitHub 未提供时只校验大小）；图片笔记删除时同步清理本机文件；分页/列表页的富文本渲染仍依赖 Flutter 的 `material.dart`（Flutter 3.50 已标记弃用，后续需整体迁移到 `package:material_ui`）。

---

## 相关链接

- 仓库：<https://github.com/lintex/cabbbage>
- 作者：<https://github.com/lintex>
- 反馈邮箱：`cabbbage@qq.com`（App 内「反馈」自动附带截图）
