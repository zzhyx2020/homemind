// lib/screens/medical/medical_report_screen.dart
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import '../../database/database_helper.dart';
import '../../models/models.dart';
import '../../utils/file_storage.dart';

class MedicalReportScreen extends StatefulWidget {
  final Member member;
  const MedicalReportScreen({super.key, required this.member});

  @override
  MedicalReportScreenState createState() => MedicalReportScreenState();
}

class MedicalReportScreenState extends State<MedicalReportScreen> {
  final _db = DatabaseHelper();
  List<MedicalReport> _reports = [];
  String _filterType = '全部';
  static const types = ['全部', '体检报告', '病历', '检查结果', '处方'];
  static const typeColors = {
    '体检报告': Color(0xFF1D9E75), '病历': Color(0xFF534AB7),
    '检查结果': Color(0xFF378ADD), '处方': Color(0xFFD85A30),
  };

  @override void initState() { super.initState(); _load(); }

  @override void didUpdateWidget(MedicalReportScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.member.id != widget.member.id) _load();
  }

  Future<void> _load() async {
    final reports = await _db.getMedicalReports(widget.member.id!);
    if (mounted) setState(() => _reports = reports);
  }

  void reload() => _load();

  void showAddSheet() => _showAddSheet();

  List<MedicalReport> get _filtered => _filterType == '全部'
      ? _reports : _reports.where((r) => r.type == _filterType).toList();

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(height: 48, child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: types.length,
        itemBuilder: (_, i) {
          final t = types[i];
          final selected = t == _filterType;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _filterType = t),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFF534AB7) : Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: selected ? const Color(0xFF534AB7) : Theme.of(context).dividerColor),
                ),
                child: Text(t, style: TextStyle(fontSize: 13,
                    color: selected ? Colors.white : null,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.normal)),
              ),
            ),
          );
        },
      )),

      Expanded(
        child: _filtered.isEmpty
            ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Text('📋', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 12),
                const Text('还没有医疗档案'),
                const SizedBox(height: 8),
                Text('点击右下角 + 添加档案', style: TextStyle(fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.45))),
              ]))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                itemCount: _filtered.length,
                itemBuilder: (_, i) => _reportCard(_filtered[i]),
              ),
      ),
    ]);
  }

  Widget _fileThumb(String path) {
    if (FileStorage.isPdf(path)) {
      return Container(
        width: 64, height: 64,
        decoration: BoxDecoration(
          color: const Color(0xFFD85A30).withOpacity(0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.picture_as_pdf, color: Color(0xFFD85A30), size: 28),
          Text('PDF', style: TextStyle(fontSize: 10, color: Color(0xFFD85A30))),
        ]),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.file(File(path), width: 64, height: 64, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(width: 64, height: 64,
              color: Theme.of(context).colorScheme.surface,
              child: const Icon(Icons.image_outlined))),
    );
  }

  Future<void> _openFile(String path) async {
    if (FileStorage.isPdf(path)) {
      final result = await OpenFilex.open(path);
      if (result.type != ResultType.done && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('无法打开文件：${result.message}')));
      }
    } else {
      final idx = 0;
      Navigator.push(context, MaterialPageRoute(
          builder: (_) => _ImageViewerScreen(paths: [path], initialIndex: idx)));
    }
  }

  Widget _reportCard(MedicalReport r) {
    final color = typeColors[r.type] ?? const Color(0xFF534AB7);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showDetail(r),
        child: Padding(padding: const EdgeInsets.all(14), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8)),
                child: Text(r.type, style: TextStyle(fontSize: 11, color: color)),
              ),
              const Spacer(),
              Text(DateFormat('yyyy年M月d日').format(r.reportDate),
                  style: TextStyle(fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                onPressed: () async { await _db.deleteMedicalReport(r.id!); _load(); },
              ),
            ]),
            const SizedBox(height: 6),
            Text(r.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
            if (r.notes != null && r.notes!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(r.notes!, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
            ],
            if (r.filePaths.isNotEmpty) ...[
              const SizedBox(height: 8),
              SizedBox(height: 64, child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: r.filePaths.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () {
                      if (FileStorage.isPdf(r.filePaths[i])) {
                        _openFile(r.filePaths[i]);
                      } else {
                        _viewImages(r.filePaths, i);
                      }
                    },
                    child: _fileThumb(r.filePaths[i]),
                  ),
                ),
              )),
            ],
          ],
        )),
      ),
    );
  }

  void _viewImages(List<String> paths, int index) {
    final imagePaths = paths.where((p) => !FileStorage.isPdf(p)).toList();
    if (imagePaths.isEmpty) return;
    final target = paths[index];
    final imageIndex = imagePaths.indexOf(target);
    Navigator.push(context, MaterialPageRoute(
        builder: (_) => _ImageViewerScreen(
            paths: imagePaths, initialIndex: imageIndex >= 0 ? imageIndex : 0)));
  }

  void _showDetail(MedicalReport r) {
    showModalBottomSheet(
      context: context, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.8, expand: false,
        builder: (ctx, ctrl) => ListView(controller: ctrl, padding: const EdgeInsets.all(24), children: [
          Text(r.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(DateFormat('yyyy年M月d日').format(r.reportDate),
              style: TextStyle(color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.5))),
          if (r.notes != null) ...[const SizedBox(height: 12), Text(r.notes!)],
          if (r.filePaths.isNotEmpty) ...[
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
              itemCount: r.filePaths.length,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () {
                  Navigator.pop(ctx);
                  if (FileStorage.isPdf(r.filePaths[i])) {
                    _openFile(r.filePaths[i]);
                  } else {
                    _viewImages(r.filePaths, i);
                  }
                },
                child: _fileThumb(r.filePaths[i]),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Future<void> _pickPdf(List<String> fileList, void Function(void Function()) set) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (result != null && result.files.single.path != null) {
        final saved = await FileStorage.copyToAppDir(
            result.files.single.path!, 'medical_reports');
        set(() => fileList.add(saved));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('选择 PDF 失败：$e')));
      }
    }
  }

  void _showAddSheet() {
    final titleCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String type = '体检报告';
    DateTime date = DateTime.now();
    final files = <String>[];

    showModalBottomSheet(
      context: context, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SingleChildScrollView(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('添加医疗档案',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              value: type,
              decoration: const InputDecoration(labelText: '类型'),
              items: ['体检报告', '病历', '检查结果', '处方']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => set(() => type = v!),
            ),
            const SizedBox(height: 12),

            TextField(controller: titleCtrl,
                decoration: const InputDecoration(labelText: '标题（必填）')),
            const SizedBox(height: 12),

            InkWell(
              onTap: () async {
                final d = await showDatePicker(
                    context: ctx, initialDate: date,
                    firstDate: DateTime(2000), lastDate: DateTime.now());
                if (d != null) set(() => date = d);
              },
              child: InputDecorator(
                  decoration: const InputDecoration(labelText: '日期'),
                  child: Text(DateFormat('yyyy年M月d日').format(date))),
            ),
            const SizedBox(height: 12),

            TextField(controller: notesCtrl, maxLines: 2,
                decoration: const InputDecoration(labelText: '备注（可选）')),
            const SizedBox(height: 16),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Theme.of(ctx).dividerColor),
              ),
              child: Column(children: [
                if (files.isNotEmpty) ...[
                  SizedBox(height: 72, child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: files.length,
                    itemBuilder: (_, i) => Stack(children: [
                      Padding(padding: const EdgeInsets.only(right: 6),
                        child: FileStorage.isPdf(files[i])
                            ? Container(width: 72, height: 72,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD85A30).withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(Icons.picture_as_pdf, color: Color(0xFFD85A30)))
                            : ClipRRect(borderRadius: BorderRadius.circular(6),
                                child: Image.file(File(files[i]),
                                    width: 72, height: 72, fit: BoxFit.cover))),
                      Positioned(top: 0, right: 4, child: GestureDetector(
                        onTap: () => set(() => files.removeAt(i)),
                        child: Container(
                          decoration: const BoxDecoration(
                              color: Colors.red, shape: BoxShape.circle),
                          child: const Icon(Icons.close, size: 16, color: Colors.white)),
                      )),
                    ]),
                  )),
                  const SizedBox(height: 10),
                ],
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final picker = ImagePicker();
                        final imgs = await picker.pickMultiImage(imageQuality: 85);
                        if (imgs.isNotEmpty) {
                          for (final img in imgs) {
                            final saved = await FileStorage.copyToAppDir(
                                img.path, 'medical_reports');
                            set(() => files.add(saved));
                          }
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('选择失败：$e')));
                        }
                      }
                    },
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('相册'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final picker = ImagePicker();
                        final img = await picker.pickImage(
                            source: ImageSource.camera, imageQuality: 85);
                        if (img != null) {
                          final saved = await FileStorage.copyToAppDir(
                              img.path, 'medical_reports');
                          set(() => files.add(saved));
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('拍照失败：$e')));
                        }
                      }
                    },
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('拍照'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickPdf(files, set),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('PDF'),
                  ),
                ]),
                if (files.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text('支持图片或 PDF 格式的体检报告、病历',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ),
              ]),
            ),

            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                if (title.isEmpty) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('请填写标题')));
                  return;
                }
                await _db.insertMedicalReport(MedicalReport(
                  memberId: widget.member.id!,
                  title: title, type: type, reportDate: date,
                  filePaths: List.from(files),
                  notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                ));
                if (ctx.mounted) Navigator.pop(ctx);
                _load();
              },
              child: const Text('保存'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ImageViewerScreen extends StatefulWidget {
  final List<String> paths;
  final int initialIndex;
  const _ImageViewerScreen({required this.paths, required this.initialIndex});
  @override State<_ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<_ImageViewerScreen> {
  late PageController _ctrl;
  late int _current;
  @override void initState() {
    super.initState();
    _current = widget.initialIndex;
    _ctrl = PageController(initialPage: widget.initialIndex);
  }
  @override void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white,
        title: Text('${_current + 1} / ${widget.paths.length}')),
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
