import 'package:cabbbage/pages/notePage/edit_note_page.dart';
import 'package:cabbbage/pages/notePage/note_detail_page.dart';
import 'package:cabbbage/pages/notePage/new_note_page.dart';
import 'package:cabbbage/pages/notePage/share_note_page.dart';

import 'package:cabbbage/pages/todo_page.dart';

import 'pages/timeline_page.dart';
import 'package:get/get.dart';

import 'components/my_drawer.dart';
import 'controllers/settings_controller.dart';
import 'models/database.dart';
import 'pages/about_page.dart';
import 'pages/grid_page.dart';
import 'pages/home_pager_page.dart';
import 'pages/manage_page.dart';
import 'pages/note_page.dart';
import 'pages/race_assistant_page.dart';
import 'pages/raceEditPage/race_edit_page.dart';
import 'pages/raceAssistantPage/race_detail_page.dart';
import 'pages/race_record_page.dart';
import 'pages/raceRecordPage/race_record_edit_page.dart';
import 'pages/referee_record_page.dart';
import 'pages/refereeRecordPage/referee_record_edit_page.dart';
import 'pages/health_page.dart';
import 'pages/sex_life_page.dart';
import 'pages/drink_page.dart';
import 'pages/rank_page.dart';
import 'pages/checklist_page.dart';
import 'pages/pace_calculate_page.dart';
import 'pages/ruler_page.dart';
import 'pages/settings_page.dart';
import 'pages/timetable_page.dart';
import 'pages/cloud_sync_page.dart';
import 'pages/page_menu_page.dart';
import 'pages/page_group_edit_page.dart';
import 'pages/welcome_page.dart';

class ControllerBind extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => SettingsController());
    Get.lazyPut(() => Database());
  }
}

class Routes {
  static final pages = [
    GetPage(
      name: '/dashboard',
      page: () => const HomePagerPage(),
      binding: ControllerBind(),
      // middlewares: ,
      transition: Transition.cupertino,
    ),
    GetPage(
      name: '/timeline',
      page: () => const TimelinePage(),
      binding: ControllerBind(),
      // middlewares: ,
    ),
    GetPage(
      name: '/todo',
      page: () => const TodoPage(),
      binding: ControllerBind(),
      // middlewares: ,
      transition: Transition.cupertino,
    ),
    GetPage(
      name: '/drawer',
      page: () => const MyDrawer(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/settings',
      page: () => const SettingPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/marathon',
      page: () => const RaceAssistantPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/raceEdit',
      page: () => const RaceEditPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/raceDetail',
      page: () => const RaceDetailPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/raceRecords',
      page: () => const RaceRecordPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/raceRecordEdit',
      page: () => const RaceRecordEditPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/refereeRecords',
      page: () => const RefereeRecordPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/refereeRecordEdit',
      page: () => const RefereeRecordEditPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/health',
      page: () => const HealthPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/sexlife',
      page: () => const SexLifePage(),
      binding: ControllerBind(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: '/drink',
      page: () => const DrinkPage(),
      binding: ControllerBind(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: '/rank',
      page: () => const RankPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/checklist',
      page: () => const CheckListPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/about',
      page: () => const AboutPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/grid',
      page: () => const GridPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/pageMenu',
      page: () => const PageMenuPage(),
      binding: ControllerBind(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: '/pageGroup',
      page: () => const PageGroupEditPage(),
      binding: ControllerBind(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: '/manage',
      page: () => const ManagePage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/note',
      page: () => const NotePage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/noteDetail',
      page: () => const NoteDetailPage(),
      binding: ControllerBind(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: '/newNote',
      page: () => const NewNotePage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/editNote',
      page: () => const EditNotePage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/shareNote',
      page: () => const ShareNotePage(),
      binding: ControllerBind(),
      transition: Transition.cupertino,
    ),
    GetPage(
      name: '/pace',
      page: () => const PaceCalculatePage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/ruler',
      page: () => const RulerPage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/timeTable',
      page: () => const TimetablePage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/welcome',
      page: () => const WelcomePage(),
      binding: ControllerBind(),
    ),
    GetPage(
      name: '/cloud',
      page: () => const CloudSyncPage(),
      binding: ControllerBind(),
    ),
  ];
}
