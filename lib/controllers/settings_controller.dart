import 'package:get/get.dart';

class SettingsController extends GetxController {
  var userName = ''.obs;

  void setUserName(String newUserName) {
    userName.value = newUserName;
  }
}
