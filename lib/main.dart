import 'package:feedback/feedback.dart';
import 'messages.dart';
import 'pages/unknown_route_page.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'models/database.dart';
import 'components/my_quote_footer.dart';
import 'theme/app_colors.dart';
import 'theme/theme.dart';
import 'package:get_storage/get_storage.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'theme/glass.dart';
import 'controllers/font_scale_controller.dart';
import 'controllers/page_menu_controller.dart';
import 'controllers/health_controller.dart';
import 'controllers/kit_controller.dart';
import 'controllers/race_extra_controller.dart';
import 'controllers/race_record_controller.dart';
import 'controllers/referee_record_controller.dart';
import 'controllers/sex_life_controller.dart';
import 'controllers/drink_controller.dart';
import 'controllers/timetable_controller.dart';
import 'controllers/weather_controller.dart';
import 'routes.dart';
import 'services/ai_summary_service.dart';
import 'services/ai_calories_service.dart';
import 'services/cloud/cloud_auth_service.dart';
import 'services/cloud/cloud_sync_service.dart';
import 'services/widget_bridge.dart';

// flutter build apk --release --build-number=14 --build-name="0.1.4"
// flutter pub cache clean 主要用于清理 Flutter 包缓存
// flutter clean 主要用于清理项目的构建文件 运行后再运行 flutter run
// flutter pub upgrade --major-versions

Future<void> main() async {
  // 定义错误界面
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      child: Container(
        color: kAccentGreen.light,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                details.exception.toString(),
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              )
            ],
          ),
        ),
      ),
    );
  };
  // 初始化Isar数据库
  WidgetsFlutterBinding.ensureInitialized();
  // 液态玻璃：预热玻璃着色器（失败不阻塞启动，组件内部会懒加载兜底）
  try {
    await LiquidGlassWidgets.initialize();
  } catch (_) {}
  await Database.initialize();
  // 初始化GetStorage，不然读取不到配置信息
  await GetStorage.init();
  // 一次性迁移：旧版「小西语录」数据转为普通笔记，并清理旧的语录存储
  await Database.migrateLegacyQuotes();
  // 一次性修复：清理与云端同步重复的内置示例笔记 / 示例赛事
  await Database.cleanupDuplicateSeedData();
  // 首屏随机会话语录（各页面滚动列表底部的最后一项）
  await refreshMyQuote();
  // 回到前台时再换一句
  WidgetsBinding.instance.addObserver(const QuoteLifecycleObserver());

  // 桌面小组件桥接：接收点击跳转路由 + 把仪表盘数据同步给 Android 原生
  WidgetBridge.init();

  // 注册全局控制器（本地 JSON 存储，不依赖 Isar 代码生成）
  Get.put(FontScaleController(), permanent: true);
  Get.put(PageMenuController(), permanent: true);
  Get.put(WeatherController(), permanent: true);
  Get.put(HealthController(), permanent: true);
  Get.put(SexLifeController(), permanent: true);
  Get.put(DrinkController(), permanent: true);
  Get.put(KitController(), permanent: true);
  Get.put(TimetableController(), permanent: true);
  Get.put(RaceExtraController(), permanent: true);
  Get.put(RaceRecordController(), permanent: true);
  Get.put(RefereeRecordController(), permanent: true);

  // 云端同步：登录态（本地持久化）+ 同步引擎（本地优先、离线可用、恢复后自动同步）
  Get.put(CloudAuthService(), permanent: true);
  Get.put(CloudSyncService(), permanent: true);
  // 日记 AI 总结（走云同步 Worker 中转，结果按天缓存在本地）
  Get.put(AiSummaryService(), permanent: true);
  // 饮食热量 AI 分析（走云同步 Worker 中转，结果随饮食记录本地保存并同步）
  Get.put(AiCaloriesService(), permanent: true);

  final storage = GetStorage();
  final bool autoDarkMode = storage.read('autoDarkMode') ?? true;
  final bool isDarkMode = storage.read('isDarkMode') == true;
  final ThemeMode themeMode = autoDarkMode
      ? ThemeMode.system
      : (isDarkMode ? ThemeMode.dark : ThemeMode.light);

  runApp(LiquidGlassWidgets.wrap(
    // 让玻璃组件跟随 App 的 ThemeMode（浅色/深色）切换
    brightnessResolver: Theme.maybeBrightnessOf,
    // 用 App 自定义的液态玻璃主题：更不透明的奶白卡片 + 去掉左右轮廓线
    theme: appGlassTheme,
    // 安卓机型差异大：自动按帧耗时在 minimal / standard / premium 之间调度，
    // 下限锁在 standard —— 否则性能一般的机型会一路降到 minimal，玻璃只剩
    // 一层纯色底，白天的液态玻璃效果就完全看不出来了
    adaptiveQuality: true,
    adaptiveConfig: const GlassAdaptiveScopeConfig(
      minQuality: GlassQuality.standard,
    ),
    child: BetterFeedback(
    child: GetMaterialApp(
      title: '开笔记',
      // showPerformanceOverlay: true,
      debugShowCheckedModeBanner: false,
      theme: lightMode,
      darkTheme: darkMode,
      themeMode: themeMode,
      builder: (context, child) {
        final fontCtrl = Get.find<FontScaleController>();
        // 液态玻璃的 GlassAppBar 标题与 GlassIconButton 默认图标色取自
        // CupertinoTheme / CupertinoColors.label，没有 CupertinoTheme 祖先时会跟着
        // 系统亮度走（白天模式仍是白字）。这里按 App 当前主题亮度显式提供
        // CupertinoTheme，保证浅色主题下玻璃控件的前景色解析为深色。
        final brightness = Theme.of(context).brightness;
        return ValueListenableBuilder<double>(
          valueListenable: fontCtrl.scaleNotifier,
          builder: (_, scale, __) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
            ),
            child: CupertinoTheme(
              data: CupertinoThemeData(brightness: brightness),
              // 液态玻璃：整个 App 的内容都叠在全局玻璃壁纸上（页面 Scaffold 已设为透明）
              child: GlassBackdrop(
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
      // 每次进入新页面，换一句随机笔记
      routingCallback: (routing) => refreshMyQuote(),
      // 第一次运行程序，显示欢迎界面
      // home: isFirstRun() ? const WelcomePage() : const DashboardPage(),
      initialRoute: isFirstRun() ? '/welcome' : '/dashboard',
      // 404页面
      unknownRoute:
          GetPage(name: '/notFound', page: () => const UnknownRoutePage()),
      // 中间件
      // routingCallback: (routing) {
      //   if (routing?.current == '/welcome') {
      //     // openAds();
      //   }
      // },
      // 路由配置表
      getPages: Routes.pages,
      // 国际化支持
      translations: Messages(), // 你的翻译
      locale: const Locale('zh', 'CN'), // 默认中文
      fallbackLocale: const Locale('en', 'US'), // 中文不存在时，使用英文

      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', 'CH'), //支持列表，中文
        Locale('en', 'US'), //支持列表，英文
      ],
    ),
    ),
  ));
}

bool isFirstRun() {
  // 判断 App 是否为第一次运行：
  // 1) 从未写入过 isFirstRun（全新安装）；
  // 2) isFirstRun 被显式置回 true（例如清除数据或后续需要重新引导时）。
  // 版本号 / buildNumber 不再参与判断，避免写死的阈值失效。
  final box = GetStorage();
  return !box.hasData('isFirstRun') || box.read('isFirstRun') == true;
}
