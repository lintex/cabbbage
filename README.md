# Cabbbage · 开笔记

![开笔记](https://img.shields.io/badge/Cabbbage-%E5%BC%80%E7%AC%94%E8%AE%B0-green)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%3E%3D3.2.2-0175C2?logo=dart&logoColor=white)
![License](https://img.shields.io/badge/License-未声明-lightgrey)

> 一个用 Flutter 写的「又卷又菜」的个人效率笔记 App：**笔记 · 待办 · 日记 · 马拉松比赛助手 · 配速计算器 · 课程表 · 尺子**，一个都不少。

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

**Cabbbage（开笔记）** 是一款跨平台（主要面向 Android / iOS）的本地优先效率工具。所有数据都保存在设备本地：结构化数据用 **Isar** 数据库，轻量配置用 **GetStorage**，无需登录、无需联网即可使用。

- 当前版本：`0.1.3+13`（见 `pubspec.yaml`）
- 状态管理：**GetX**（路由、依赖注入、响应式）
- 本地数据库：**Isar 3**（`Note`、`Marathon` 两张表）

---

## 功能清单

| 模块 | 入口路由 | 说明 |
| --- | --- | --- |
| 仪表盘 | `/dashboard` | 首页。每日积分柱状图、最近 3 场赛事环形倒计时、最近待办（可直接新建）、笔记横滑卡片、快捷输入（相册图片 / 新建待办 / 剪贴板一键记录 / 新建笔记） |
| 日记时间线 | `/timeline` | 按创建时间倒序展示最近 50 条记录（含草稿），底部输入框发送后生成草稿（`cabId = 10`），双击进入编辑 |
| 笔记 | `/note` | 笔记列表（按置顶优先、创建时间倒序，最多 50 条）。点击看详情、双击编辑、长按复制/删除/分享，右上角菜单可置顶 |
| 笔记详情 / 新建 / 编辑 | `/noteDetail`、`/newNote`、`/editNote` | 编辑页支持 **笔记 / 待办 / 草稿 互转**、置顶、复制、保存、删除；新建页带简易工具栏（加粗、标题、插图、行内代码、粘贴） |
| 待办 | `/todo` | 勾选切换完成（`cabId` 在 `0`/`1` 间切换）、左滑删除、双击编辑；右下角浮动按钮新增 |
| 马拉松比赛助手 | `/marathon` | 记录赛事名称、时间、起终点、酒店、领物点、参赛号、中签状态；支持新增 / 编辑 / 删除，未过期赛事按时间排序，未中签与已过期赛事分组折叠 |
| 马拉松详情 / 新建 / 编辑 | `/marathonDetail`、`/newMarathon`、`/editMarathon` | 赛事信息维护与倒计时 |
| 配速计算器 | `/pace` | 全马 `42.195` / 半马 `21.0975` / 十公里 / 五公里快捷距离；**时间 ↔ 配速** 双向换算，同步给出时速、大众等级与每公里用时表 |
| 课程表 | `/timeTable` | 周一至周五的固定周课表（数据写在页面代码里）。注意页面标题叫「课程表」，路由名是 `/timeTable` |
| 尺子 | `/ruler` | 基于屏幕对角线估算物理尺寸的 `cm` / `inch` 双刻度尺（`CustomPainter` 绘制） |
| 设置 | `/settings` | 昵称、UUID 复制、首次运行开关、自动黑夜模式、手动黑夜模式、系统管理入口 |
| 关于 | `/about` | 版本号、检查更新（腾讯云 API 网关接口）、版权信息；**连点 logo 7 次** 可进入隐藏的 `/manage` 管理页 |
| 全部功能 | `/grid` | 功能宫格聚合入口 |
| 欢迎页 | `/welcome` | 首次运行 / 新构建号首次启动时展示，负责写入默认配置与示例数据 |
| 404 | `/notFound` | 未知路由兜底 |

其他细节：

- **主题**：日间 / 夜间双主题（`lib/theme/theme.dart`），支持「跟随系统自动切换」和手动切换，状态存 `GetStorage` 的 `autoDarkMode`、`isDarkMode`。
- **字体**：内置 `霞鹜文楷`、`字语相思体`、`干就完事了`、`方正大标宋`、`DigitalNumbers`。
- **反馈**：抽屉里的「反馈」使用 `feedback` 截图并通过系统邮件发送给 `cabbbage@qq.com`（需设备已配置邮件客户端）。
- **图片**：仪表盘的图片快捷按钮会调用 `image_picker` 选图，将图片路径以 `cabId = 8` 存入 `Note.text`。

---

## 技术栈

| 分类 | 选型 | 备注 |
| --- | --- | --- |
| 框架 | Flutter（SDK `>=3.2.2 <4.0.0`） | 支持 android / ios / web / windows / macos / linux 平台目录，主力移动端 |
| 状态管理 | `get: ^4.6.6` | 路由、依赖注入、`Obx` / `GetBuilder` |
| 本地数据库 | `isar: ^3.1.0+1` | 配合 `isar_generator`、`build_runner` 生成 `.g.dart` |
| 键值存储 | `get_storage: ^2.1.1` | 配置、版本号、UUID 等 |
| 图表 | `fl_chart: ^0.68.0`、`percent_indicator` | 柱状图、环形进度 |
| 交互组件 | `flutter_slidable`、`badges`、`readmore`、`vibration` | 滑动操作、徽标、展开全文、震动反馈 |
| 系统能力 | `path_provider`、`package_info_plus`、`image_picker`、`clipboard`、`flutter_email_sender`、`feedback`、`uuid` | 路径、版本、选图、剪贴板、邮件反馈 |
| 国际化 | `flutter_localizations` + 自定义 `Messages` | 默认 `zh_CN`，回退 `en_US` |
| 代码规范 | `flutter_lints: ^4.0.0` | 配置见 `analysis_options.yaml` |

---

## 目录结构

```text
cabbbage/
├── lib/
│   ├── main.dart                    # 应用入口：错误页、Isar/GetStorage 初始化、GetMaterialApp、首次运行判断
│   ├── routes.dart                  # GetX 路由表 Routes.pages + 依赖注入 ControllerBind
│   ├── messages.dart                # 国际化文案
│   ├── controllers/
│   │   └── settings_controller.dart # 昵称、版本号等全局响应式状态
│   ├── models/
│   │   ├── database.dart            # Isar 封装 + 响应式数据列表 + 全部 CRUD
│   │   ├── note.dart / note.g.dart  # 笔记/待办模型（Isar collection，.g.dart 为生成文件）
│   │   ├── marathon.dart / marathon.g.dart  # 马拉松赛事模型
│   │   └── weather_model.dart       # 天气 JSON 模型（暂未接入页面）
│   ├── pages/
│   │   ├── dashboard_page.dart      # 仪表盘首页
│   │   ├── welcome_page.dart        # 首次运行欢迎页 & 默认数据初始化
│   │   ├── note_page.dart           # 笔记列表
│   │   ├── notePage/                # 笔记新建/编辑/详情/工具栏
│   │   ├── todo_page.dart           # 待办
│   │   ├── timeline_page.dart       # 日记时间线
│   │   ├── marathon_page2.dart      # 马拉松助手（当前使用，Isar 版）
│   │   ├── marathonPage/            # 赛事新建/编辑/详情、列表项、辅助函数
│   │   ├── pace_calculate_page.dart # 配速计算器
│   │   ├── paceCalculatePage/       # 配速输入框组件
│   │   ├── timetable_page.dart      # 课程表
│   │   ├── timetablePage/           # 课表单元格组件
│   │   ├── ruler_page.dart          # 尺子
│   │   ├── grid_page.dart           # 全部功能宫格
│   │   ├── settings_page.dart       # 设置页
│   │   ├── manage_page.dart         # 隐藏管理页（修改本地版本号等）
│   │   ├── about_page.dart          # 关于 / 检查更新
│   │   └── unknown_route_page.dart  # 404
│   ├── components/                  # 30+ 个自定义 UI 组件（MyAppBar、MyCard、MyCheckbox…）
│   ├── theme/theme.dart             # lightMode / darkMode 与调色板变量
│   └── tools/tools.dart             # 日期、倒计时、UUID、反馈截图落盘等工具函数
├── assets/
│   ├── fonts/                       # 5 个自定义字体
│   ├── images/                      # logo、头像、about 图、尺子图等
│   └── weatherAnimation/            # Lottie 天气动画 JSON（预留）
├── test/widget_test.dart            # Flutter 模板测试（尚未适配本项目）
├── android/ ios/ web/ ...           # 各平台工程
├── pubspec.yaml
└── analysis_options.yaml
```

> 代码总量约 1 万行，其中 `lib/components/` 和 `lib/pages/` 是改动最频繁的区域。

---

## 架构与关键约定

### 1. 启动流程

```text
main()
 ├─ 注册 ErrorWidget.builder（绿色错误页，显示异常文本）
 ├─ WidgetsFlutterBinding.ensureInitialized()
 ├─ Database.initialize()   → Isar.open([MarathonSchema, NoteSchema])
 ├─ GetStorage.init()
 └─ runApp(BetterFeedback > GetMaterialApp)
       initialRoute: isFirstRun() ? '/welcome' : '/dashboard'
       theme / darkTheme 取自 GetStorage 的 isDarkMode
       locale zh_CN，getPages: Routes.pages
```

`isFirstRun()`（`lib/main.dart`）满足任一条件即为首次运行：

1. 没有 `isFirstRun` 键；
2. 本地记录 `buildNumber < 13`（当前阈值，发新版时同步调整）；
3. `isFirstRun == true`（由设置页开关写入）。

`/welcome` 点击「进入程序」会写入默认配置：`isFirstRun = false`、`version = 240704`、`buildNumber = 13`、`buildName = 0.1.3`，并初始化 `userName = Guest`、`uuid`、`autoDarkMode = true`、`isDarkMode = false`。

### 2. 数据层（`lib/models/database.dart`）

`Database` 继承 `GetxController`，通过 `ControllerBind` 以 `Get.lazyPut` 注入；`static late Isar isar` 全局单例。所有可观察列表都是 `[...].obs`，页面通过 `Obx` 或 `GetBuilder<Database>` 订阅刷新。

- **`Note`**：`id`（自增）、`text`、`createdTime`、`lastEditedTime`、`cabId`
- **`Marathon`**：`id`（自增）、`name`、`time`、`start`、`finish`、`hotel`、`packet`、`bibNumber`、`isChosen`

#### `Note.cabId` 分类约定（重要）

| `cabId` | 含义 | 备注 |
| --- | --- | --- |
| `0` | 未完成待办 | 新建待办默认值 |
| `1` | 已完成待办 | 待办勾选即 `0 ↔ 1` 切换 |
| `8` | 图片记录 | `text` 存图片本地路径 |
| `10` | 草稿 | 时间线底部输入生成 |
| `250` | 普通笔记 | `addNote()` 默认值 |
| `255` | 置顶笔记 | `setTopNote()`；笔记列表按 `cabId` 降序让置顶靠前 |

对应的查询规则：

- `currentNotes`：`cabId > 249`，按 `cabId` 降序、`createdTime` 降序，最多 50 条 → 笔记页 / 首页笔记卡片
- `todos`：`cabId < 2`，按 `cabId`、`lastEditedTime` 降序 → 待办页
- `lastNotes` / `lastTodos`：最近 5 条笔记 / 3 条待办 → 首页
- `allNotes`：全部记录按创建时间倒序最多 50 条 → 时间线

#### `Marathon.isChosen` 状态约定

| 值 | 含义 |
| --- | --- |
| `0` | 未报名 |
| `1` | 已中签 |
| `2` | 未中签 |
| `3` | 已报名 |

文案映射在 `lib/pages/marathonPage/marathon_func.dart` 的 `chosenState()`。查询规则：

- `allMarathons`：未过期且 `isChosen != 2`（即排除未中签），按时间升序
- `stillMarathons`：未过期最近 3 条 → 首页倒计时
- `noChosenMarathons`：未中签且未过期 → 助手页「未中签比赛」
- `expiredMarathons`：已过期，按时间倒序 → 助手页「已过期比赛」

> ⚠️ 修改 `cabId` / `isChosen` 的取值含义时，务必全局搜索所有引用点（`database.dart`、`my_card_content.dart`、`todo_page.dart`、`edit_note_page.dart`、`marathon_func.dart`、`my_marathon_list_tile.dart` 等），否则筛选和展示会错位。

### 3. 路由与依赖注入

- 所有页面在 `lib/routes.dart` 的 `Routes.pages` 注册，统一挂载 `ControllerBind()`。
- 页面跳转使用 `Get.toNamed('/xxx', arguments: ...)`；编辑页通过 `Get.arguments` 接收 `Note` / `Marathon` 对象。
- 部分列表页用 `GetBuilder<Database>`（而非 `Obx` 包 `ListView`），这是历史踩坑后的写法，改动时保留即可。

### 4. 主题

`theme/theme.dart` 同时导出颜色常量（`bg`、`blue`、`blueBg`…）和 `lightMode`、`darkMode` 两套 `ThemeData`。页面中大量使用 `Theme.of(context).colorScheme.primary / inversePrimary / tertiary` 等语义色，改配色时优先改 `theme.dart`，不要在页面里硬编码。

---

## 快速开始

### 环境要求

- Flutter SDK：3.x（Dart `>=3.2.2 <4.0.0`）
- 如需重新生成模型代码：`isar_generator` + `build_runner`（已在 `dev_dependencies`）

### 运行

```bash
flutter pub get
flutter run
```

### 修改模型后重新生成代码

```bash
dart run build_runner build --delete-conflicting-outputs
```

> `note.g.dart` 与 `marathon.g.dart` 是生成文件，不要手改；改字段请改 `note.dart` / `marathon.dart` 后重新生成。

### 构建

```bash
# Android 示例（与 main.dart 顶部注释一致）
flutter build apk --release --build-name="0.1.4" --build-number=14

# iOS
flutter build ios --release
```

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
| 首页布局、模块顺序、快捷按钮 | `lib/pages/dashboard_page.dart` |
| 笔记的增删改查、排序、数量限制 | `lib/models/database.dart` |
| `Note` 字段 / 新增表字段 | `lib/models/note.dart` → 重新 `build_runner` |
| 待办勾选/删除交互 | `lib/components/my_todo_tile.dart`、`lib/pages/todo_page.dart` |
| 笔记卡片样式与长按菜单 | `lib/components/my_card.dart`、`my_card_content.dart` |
| 笔记编辑菜单（转待办/笔记/草稿） | `lib/pages/notePage/edit_note_page.dart` |
| 赛事字段与状态文案 | `lib/models/marathon.dart`、`lib/pages/marathonPage/marathon_func.dart` |
| 马拉松列表分组/折叠 | `lib/pages/marathon_page2.dart` |
| 配速算法 / 等级表 | `lib/pages/pace_calculate_page.dart` |
| 课程表内容 | `lib/pages/timetable_page.dart` |
| 尺子刻度绘制 | `lib/pages/ruler_page.dart` |
| 新增页面 | `lib/pages/` 新建 + `lib/routes.dart` 注册路由 + 在 `my_drawer.dart` 或 `grid_page.dart` 加入口 |
| 全局配色 / 日夜主题 | `lib/theme/theme.dart` |
| 通用组件 | `lib/components/my_*.dart` |
| 日期/倒计时/UUID 工具 | `lib/tools/tools.dart` |
| 版本号与检查更新接口 | `lib/pages/about_page.dart`（`UserProvider.getVersion`） |
| 首次运行初始化数据 | `lib/pages/welcome_page.dart`、`lib/main.dart` 的 `isFirstRun()` |

### 新增页面模板

1. 在 `lib/pages/` 下创建页面（遵循 `const XxxPage({super.key})` 写法）；
2. 在 `lib/routes.dart` 的 `Routes.pages` 中新增 `GetPage`，通常带上 `binding: ControllerBind()` 和 `transition: Transition.cupertino`；
3. 在抽屉 `lib/components/my_drawer.dart` 或宫格 `lib/pages/grid_page.dart` 添加入口；
4. 页内 AppBar 优先用 `MyAppBar(title: '标题')`，保持风格统一。

### 组件命名约定

- 自定义组件统一放在 `lib/components/`，文件名和类名以 `My` 开头（如 `my_app_bar.dart` → `MyAppBar`）；
- 页面私有子组件放在对应 `pages/xxxPage/` 子目录，文件名同样带 `my_` 前缀。

---

## 版本发布清单

每次发版按顺序检查：

1. `pubspec.yaml`：`version: x.y.z+buildNumber` 递增；
2. `lib/pages/welcome_page.dart`：更新 `version`、`buildName`、`buildNumber` 三个写入值；
3. `lib/main.dart`：`isFirstRun()` 中的 `buildNumber` 阈值（当前 `< 13`）按需调整——调大后老用户升级会再次进入欢迎页；
4. 如有数据库模型变更：执行 `build_runner` 并确认旧数据兼容；
5. 构建：`flutter build apk --release --build-name="x.y.z" --build-number=<buildNumber>`；
6. 关于页「检查更新」返回的版本由 `UserProvider.getVersion()` 指向的远程接口提供，发布后同步更新远端版本数据。

---

## 常见问题

**Q：改了模型字段后编译报错找不到 getter？**
A：执行 `dart run build_runner build --delete-conflicting-outputs` 重新生成 `.g.dart`。

**Q：明明已经打开过 App，还是每次进欢迎页？**
A：检查 `isFirstRun()` 三个条件：是否有 `isFirstRun` 键、本地 `buildNumber` 是否小于阈值 13、`isFirstRun` 是否被设置页置为 `true`。

**Q：首页/列表数据不刷新？**
A：`Database` 内方法的末尾都会调用 `update()` 并重新 `fetchNotes()`/`fetchMarathons()`；新增写操作时保持这个模式。`Obx` 只对真正读取过的 `.obs` 敏感，`ListView` 场景按现有代码使用 `GetBuilder`。

**Q：提示 Isar 初始化失败或数据异常？**
A：Isar 数据库文件位于 `getApplicationDocumentsDirectory()`；开发期如需重置，可在设备上卸载重装或清除应用数据。`main()` 里 `Database.initialize()` 必须在 `runApp` 之前 `await`。

**Q：`flutter pub get` 慢或失败？**
A：可切换国内镜像源；若遇到奇怪的构建缓存问题，按 `flutter clean` → `flutter pub get` 顺序处理。

---

## 已知遗留与待办

以下内容为现状记录，改动相关功能时注意绕开或顺手清理：

- **旧版马拉松页面**：`lib/pages/marathon_page.dart`、`lib/pages/marathonPage/marathon_controller.dart`、`my_floating_action_button.dart` 是早期基于 `GetStorage` 的实现，**当前路由实际使用的是 `marathon_page2.dart`（Isar 版）**，改功能别改错文件。
- **设置页备份**：`lib/pages/settings_page_bak.dart` 为历史备份；现行 `settings_page.dart` 顶部搜索框、自动黑夜模式的切换逻辑仍较简陋。
- **模板测试**：`test/widget_test.dart` 仍是 Flutter 新建项目的默认计数器测试，未适配本项目。
- **天气模块**：`lib/models/weather_model.dart` 与 `assets/weatherAnimation/` 下的 Lottie 动画目前没有页面调用，为后续功能预留。
- **欢迎页示例笔记判断**：`welcome_page.dart` 中写入示例笔记前的判断条件写的是 `db.allMarathons.isEmpty`（应为笔误/复制遗留），可能影响首次初始化行为。
- **包名**：Android `applicationId` 为 `com.example.xiao_note`，iOS Bundle ID 为 `com.example.xiaoNote`，正式发布前建议替换为正式域名包名。
- **未使用的依赖**：`provider`、`flutter_slidable` 之外的个别依赖当前引用很少，可在后续整理。

---

## 相关链接

- 仓库：<https://github.com/lintex/cabbbage>
- 作者：<https://github.com/lintex>
- 反馈邮箱：`cabbbage@qq.com`（App 内「反馈」自动附带截图）
