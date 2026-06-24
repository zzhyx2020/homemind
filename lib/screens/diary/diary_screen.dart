// lib/screens/diary/diary_screen.dart — 日记页面（照片可点击放大）
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import '../../database/database_helper.dart';
import '../../database/app_data_refresh.dart';
import '../../models/models.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});
  @override State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final _db = DatabaseHelper();
  List<DiaryEntry> _entries = [];
  static const moods = ['😊 开心', '😌 平静', '😢 难过', '😡 生气', '🥰 感动', '🎉 兴奋'];
  static const moodColors = {
    '😊 开心': Color(0xFF1D9E75), '😌 平静': Color(0xFF534AB7),
    '😢 难过': Color(0xFF378ADD), '😡 生气': Color(0xFFD85A30),
    '🥰 感动': Color(0xFFD4537E), '🎉 兴奋': Color(0xFFBA7517),
  };

  @override void initState() {
    super.initState();
    AppDataRefresh.instance.addListener(_onDataRestored);
    _loadEntries();
  }

  @override void dispose() {
    AppDataRefresh.instance.removeListener(_onDataRestored);
    super.dispose();
  }

  void _onDataRestored() {
    if (mounted) _loadEntries();
  }

  Future<void> _loadEntries() async {
    final entries = await _db.getAllDiaries();
    if (mounted) setState(() => _entries = entries);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('家庭日记')),
      body: _entries.isEmpty
          ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('📖', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 16),
              const Text('还没有日记'),
              TextButton.icon(onPressed: _showAddSheet,
                  icon: const Icon(Icons.add), label: const Text('写第一篇日记')),
            ]))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
              itemCount: _entries.length,
              itemBuilder: (_, i) => _buildCard(_entries[i]),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddSheet,
        backgroundColor: const Color(0xFF534AB7), foregroundColor: Colors.white,
        child: const Icon(Icons.edit_outlined),
      ),
    );
  }

  Widget _buildCard(DiaryEntry entry) {
    final moodColor = moodColors[entry.mood] ?? const Color(0xFF888780);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showDetailSheet(entry),
        child: Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(entry.title,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
              Text(DateFormat('M月d日').format(entry.entryDate),
                  style: TextStyle(fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
            ]),
            if (entry.mood != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: moodColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10)),
                child: Text(entry.mood!, style: TextStyle(fontSize: 11, color: moodColor)),
              ),
            ],
            const SizedBox(height: 8),
            Text(entry.content, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7), height: 1.5)),
            if (entry.photoPaths.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(height: 68, child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: entry.photoPaths.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () => _viewImages(entry.photoPaths, i),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(File(entry.photoPaths[i]),
                          width: 68, height: 68, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(width: 68, height: 68,
                              color: Theme.of(context).colorScheme.surface,
                              child: const Icon(Icons.broken_image_outlined))),
                    ),
                  ),
                ),
              )),
            ],
          ]),
        ),
      ),
    );
  }

  void _viewImages(List<String> paths, int index) {
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => _FullscreenImageViewer(paths: paths, initialIndex: index)));
  }

  void _showDetailSheet(DiaryEntry entry) {
    showModalBottomSheet(
      context: context, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(initialChildSize: 0.85, expand: false,
        builder: (ctx, ctrl) => ListView(controller: ctrl, padding: const EdgeInsets.all(24), children: [
          Text(entry.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(DateFormat('yyyy年M月d日').format(entry.entryDate),
              style: TextStyle(color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.5), fontSize: 13)),
          if (entry.mood != null) ...[const SizedBox(height: 8),
            Text(entry.mood!, style: const TextStyle(fontSize: 16))],
          const SizedBox(height: 16),
          Text(entry.content, style: const TextStyle(fontSize: 15, height: 1.7)),
          if (entry.photoPaths.isNotEmpty) ...[
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
              itemCount: entry.photoPaths.length,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => _viewImages(entry.photoPaths, i),
                child: ClipRRect(borderRadius: BorderRadius.circular(8),
                    child: Image.file(File(entry.photoPaths[i]), fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                            color: Theme.of(ctx).colorScheme.surface,
                            child: const Icon(Icons.broken_image_outlined)))),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () { Navigator.pop(ctx); _showAddSheet(existing: entry); },
              icon: const Icon(Icons.edit_outlined), label: const Text('编辑'),
            )),
            const SizedBox(width: 12),
            Expanded(child: OutlinedButton.icon(
              onPressed: () async {
                await _db.deleteDiary(entry.id!);
                if (ctx.mounted) Navigator.pop(ctx);
                _loadEntries();
              },
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              label: const Text('删除', style: TextStyle(color: Colors.red)),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)),
            )),
          ]),
        ]),
      ),
    );
  }

  void _showAddSheet({DiaryEntry? existing}) {
    final titleCtrl   = TextEditingController(text: existing?.title);
    final contentCtrl = TextEditingController(text: existing?.content);
    String? selectedMood = existing?.mood;
    DateTime date = existing?.entryDate ?? DateTime.now();
    List<String> photos = List.from(existing?.photoPaths ?? []);
    final picker = ImagePicker();

    showModalBottomSheet(
      context: context, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(existing == null ? '写日记' : '编辑日记',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            InkWell(
              onTap: () async {
                final d = await showDatePicker(context: ctx, initialDate: date,
                    firstDate: DateTime(2000), lastDate: DateTime.now());
                if (d != null) set(() => date = d);
              },
              child: InputDecorator(decoration: const InputDecoration(labelText: '日期'),
                  child: Text(DateFormat('yyyy年M月d日').format(date))),
            ),
            const SizedBox(height: 12),
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: '标题')),
            const SizedBox(height: 12),
            TextField(controller: contentCtrl, maxLines: 5,
                decoration: const InputDecoration(labelText: '内容', alignLabelWithHint: true)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: moods.map((mood) {
              final sel = selectedMood == mood;
              return GestureDetector(
                onTap: () => set(() => selectedMood = sel ? null : mood),
                child: Chip(label: Text(mood, style: const TextStyle(fontSize: 12)),
                    backgroundColor: sel ? const Color(0xFF534AB7) : null,
                    labelStyle: TextStyle(color: sel ? Colors.white : null)),
              );
            }).toList()),
            const SizedBox(height: 12),
            Row(children: [
              TextButton.icon(
                onPressed: () async {
                  final imgs = await picker.pickMultiImage();
                  if (imgs.isNotEmpty) set(() => photos.addAll(imgs.map((e) => e.path)));
                },
                icon: const Icon(Icons.photo_library_outlined), label: const Text('添加照片'),
              ),
              if (photos.isNotEmpty) Text('${photos.length} 张',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF534AB7))),
            ]),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                final content = contentCtrl.text.trim();
                if (title.isEmpty || content.isEmpty) return;
                if (existing == null) {
                  await _db.insertDiary(DiaryEntry(title: title, content: content,
                      entryDate: date, mood: selectedMood, photoPaths: photos));
                } else {
                  await _db.updateDiary(DiaryEntry(id: existing.id, title: title, content: content,
                      entryDate: date, mood: selectedMood, photoPaths: photos));
                }
                if (ctx.mounted) Navigator.pop(ctx);
                _loadEntries();
              },
              child: const Text('保存'),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── 全屏图片查看器 ──
class _FullscreenImageViewer extends StatefulWidget {
  final List<String> paths;
  final int initialIndex;
  const _FullscreenImageViewer({required this.paths, required this.initialIndex});
  @override State<_FullscreenImageViewer> createState() => _FullscreenImageViewerState();
}

class _FullscreenImageViewerState extends State<_FullscreenImageViewer> {
  late PageController _ctrl;
  late int _current;
  @override void initState() {
    super.initState();
    _current = widget.initialIndex;
    _ctrl = PageController(initialPage: widget.initialIndex);
  }
  @override void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black, foregroundColor: Colors.white,
        title: Text('${_current + 1} / ${widget.paths.length}'),
      ),
      body: PageView.builder(
        controller: _ctrl,
        itemCount: widget.paths.length,
        onPageChanged: (i) => setState(() => _current = i),
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 0.5, maxScale: 5.0,
          child: Center(child: Image.file(File(widget.paths[i]),
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.broken_image, color: Colors.white, size: 64))),
        ),
      ),
    );
  }
}
