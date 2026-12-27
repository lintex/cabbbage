import 'package:cabbbage/components/my_quote_footer.dart';
import 'package:cabbbage/components/note_image.dart';
import 'package:cabbbage/models/database.dart';
import 'package:cabbbage/pages/notePage/note_editor.dart';
import 'package:cabbbage/tools/tools.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cabbbage/theme/glass.dart';

/// 新建笔记：所见即所得富文本编辑 + 图片附件，保存前校验非空。
class NewNotePage extends StatefulWidget {
  const NewNotePage({super.key});

  @override
  State<NewNotePage> createState() => _NewNotePageState();
}

class _NewNotePageState extends State<NewNotePage> {
  final Database ndb = Get.find<Database>();
  final NoteEditingController controller = NoteEditingController();
  final List<String> _images = [];
  bool _picking = false;
  bool _saving = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_picking) return;
    _picking = true;
    try {
      final picked = await ImagePicker().pickMultiImage();
      if (picked.isEmpty) return;
      final added = <String>[];
      for (final p in picked) {
        added.add(await Tools.savePickedImageToAppDir(p.path));
      }
      if (!mounted) return;
      setState(() => _images.addAll(added));
    } catch (e) {
      if (!mounted) return;
      Get.snackbar('失败', '图片添加失败：$e',
          duration: const Duration(seconds: 2),
          snackPosition: SnackPosition.BOTTOM);
    } finally {
      _picking = false;
    }
  }

  void _removeImage(int index) {
    if (index < 0 || index >= _images.length) return;
    setState(() => _images.removeAt(index));
  }

  void _previewImage(int index) {
    showNoteImageViewer(context, _images, initialIndex: index);
  }

  Future<void> _save() async {
    if (_saving) return;
    final text = controller.text.trim();
    if (text.isEmpty && _images.isEmpty) {
      Get.snackbar('提示', '内容不能为空',
          duration: const Duration(seconds: 1),
          snackPosition: SnackPosition.BOTTOM);
      return;
    }
    _saving = true;
    try {
      await ndb.addNote(text, images: List<String>.from(_images));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      _saving = false;
      if (!mounted) return;
      Get.snackbar('保存失败', '$e',
          duration: const Duration(seconds: 2),
          snackPosition: SnackPosition.BOTTOM);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassBar(
        title: const Text('新笔记', style: TextStyle(fontSize: 18)),
        centerTitle: true,
        leading: const GlassBackButton(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: NoteSavePill(onPressed: _save)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Column(
                children: [
                  NoteEditorCard(
                    controller: controller,
                    hint: '现在的想法是...',
                    autofocus: true,
                    minLines: 15,
                    images: _images,
                    onRemoveImage: _removeImage,
                    onTapImage: _previewImage,
                  ),
                  // 随机语录：页面内容最后一项，随页面滚动
                  const MyQuoteFooter(padding: EdgeInsets.fromLTRB(18, 18, 18, 8)),
                ],
              ),
            ),
          ),
          // 底部固定格式工具栏，随键盘上浮
          NoteFormatBar(controller: controller, onPickImage: _pickImages),
        ],
      ),
    );
  }
}