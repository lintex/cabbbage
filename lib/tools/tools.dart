import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class Tools {
  static String getDate(DateTime d) {
    var weekday = [" ", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"];
    return "${d.year}年${d.month}月${d.day}日${weekday[d.weekday]}";
  }

  static String getFullDateTime(DateTime d) {
    return "${d.year}年${d.month}月${d.day}日 ${d.hour}:${d.minute.toString().padLeft(2, '0')}";
  }

  // 计算两个时间间隔多少天
  static String diffDays(DateTime d) {
    return (d.difference(DateTime.now()).inDays.abs() + 1).toString();
  }

  //【马拉松助手】计算还有多少小时
  static String diffHours(DateTime d) {
    return (d.difference(DateTime.now()).inHours -
            d.difference(DateTime.now()).inDays * 24)
        .toString();
  }

  //【马拉松助手】计算还有多少分钟
  static String diffMinutes(DateTime d) {
    return (d.difference(DateTime.now()).inMinutes -
            d.difference(DateTime.now()).inHours * 60)
        .toString()
        .padLeft(2, '0');
  }

  //【马拉松助手】计算还有多少秒
  static String diffSeconds(DateTime d) {
    return (d.difference(DateTime.now()).inSeconds -
            d.difference(DateTime.now()).inMinutes * 60)
        .toString()
        .padLeft(2, '0');
  }

  //* 天气+时间标题
  static String getTitle() {
    DateTime d = DateTime.now();
    var weekday = [" ", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "星期日"];
    return "🌤️ ${d.month}月${d.day}日 ${weekday[d.weekday]}";
  }

  //* 生成UUID
  static String getUUID() {
    return const Uuid().v1();
  }

  //* 两位补零
  static String pad2(int n) => n < 10 ? '0$n' : '$n';

  //* 生成日期字符串 "yyyy-MM-dd"（offsetDays 可为负，表示往前推）
  static String dateStr([int offsetDays = 0]) {
    final now = DateTime.now();
    final d = DateTime(now.year, now.month, now.day)
        .add(Duration(days: offsetDays));
    return '${d.year}-${pad2(d.month)}-${pad2(d.day)}';
  }

  //* 把 "yyyy-MM-dd" 显示成 "MM-dd"（用于列表）
  static String fmtMD(String date) {
    if (date.length >= 10) return date.substring(5);
    return date;
  }

  //* 生成简短唯一 id（用于本地 JSON 存储的清单/语录等）
  static int _idSeq = 0;
  static String newId() {
    _idSeq++;
    return '${DateTime.now().microsecondsSinceEpoch}_$_idSeq';
  }

  //* 把用户选中的图片复制到应用文档目录，返回持久化路径（避免相册缓存失效）
  static Future<String> savePickedImageToAppDir(String sourcePath) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/note_images');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final dot = sourcePath.lastIndexOf('.');
    final ext = dot >= 0 ? sourcePath.substring(dot) : '.jpg';
    final target = '${folder.path}/${newId()}$ext';
    await File(sourcePath).copy(target);
    return target;
  }

  //* 图片保存到临时目录
  static Future<String> writeImageToStorage(
      Uint8List feedbackScreenshot) async {
    final Directory output = await getTemporaryDirectory();
    final String screenshotFilePath = '${output.path}/feedback.png';
    final File screenshotFile = File(screenshotFilePath);
    String response;
    try {
      await screenshotFile.writeAsBytes(feedbackScreenshot);
      response = 'success';
    } catch (error) {
      debugPrint("[Error]${error.toString()}");
      response = error.toString();
    }
    if (response == "success") {
      debugPrint("[Tools]图片保存成功！");
    }
    return screenshotFilePath;
  }

// ? 自定义snackbar Instance member 'mySnackbar' can't be accessed using static access.
  void mySnackbar(String title, String message) {
    Get.snackbar(
      title,
      message,
      duration: const Duration(seconds: 2),
    );
  }
}
