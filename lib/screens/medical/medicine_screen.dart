import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../database/medicine_scheduler.dart';
import '../../models/models.dart';

class MedicineScreen extends StatefulWidget {
  final Member member;
  const MedicineScreen({super.key, required this.member});

  @override
  MedicineScreenState createState() => MedicineScreenState();
}

class MedicineScreenState extends State<MedicineScreen> {
  final _db = DatabaseHelper();
  List<Medicine> _medicines = [];
  Map<int, double> _remaining = {};
  Map<int, List<MedicineDoseEntry>> _todayEntries = {};
  Map<int, List<MedicineDoseEntry>> _recentLogs = {};

  @override void initState() {
    super.initState();
    _load();
  }

  @override void didUpdateWidget(MedicineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.member.id != widget.member.id) _load();
  }

  Future<void> _load() async {
    await MedicineScheduler().runAutoDoseCheck();
    final meds = await _db.getMedicines(widget.member.id!);
    final remaining = <int, double>{};
    final todayEntries = <int, List<MedicineDoseEntry>>{};
    final recentLogs = <int, List<MedicineDoseEntry>>{};
    for (final m in meds) {
      final used = await _db.getTotalUsed(m.id!);
      remaining[m.id!] = (m.initialAmount - used).clamp(0, double.infinity);
      todayEntries[m.id!] = await _db.getDoseEntriesForDate(m.id!, DateTime.now());
      recentLogs[m.id!] = await _db.getDoseEntries(m.id!, limit: 30);
    }
    if (mounted) setState(() {
      _medicines = meds;
      _remaining = remaining;
      _todayEntries = todayEntries;
      _recentLogs = recentLogs;
    });
  }

  void reload() => _load();

  Future<void> _addManualDose(Medicine med) async {
    await _db.insertDoseEntry(MedicineDoseEntry(
      medicineId: med.id!,
      takenAt: DateTime.now(),
      source: 'manual',
      amount: med.amountPerDose,
    ));
    await _load();
  }

  Future<void> _removeLastManualDose(Medicine med) async {
    final entries = _todayEntries[med.id!] ?? [];
    if (entries.isEmpty) return;
    final last = entries.last;
    await _db.deleteDoseEntry(last.id!);
    await _load();
  }

  Future<void> _setDoseMode(Medicine med, String mode) async {
    await _db.updateMedicine(med.copyWith(doseMode: mode));
    await MedicineScheduler().runAutoDoseCheck();
    await _load();
  }

  void showAddSheet() => _showAddSheet();

  @override
  Widget build(BuildContext context) {
    if (_medicines.isEmpty) {
      return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('💊', style: TextStyle(fontSize: 48)),
        const SizedBox(height: 12),
        const Text('还没有药物记录'),
        const SizedBox(height: 8),
        Text('点击右下角 + 添加药物', style: TextStyle(fontSize: 13,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.45))),
      ]));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: _medicines.length,
      itemBuilder: (_, i) => _medicineCard(_medicines[i]),
    );
  }

  Widget _medicineCard(Medicine med) {
    final remaining = _remaining[med.id!] ?? 0;
    final todayEntries = _todayEntries[med.id!] ?? [];
    final todayTimes = todayEntries.length;
    final percent = med.initialAmount > 0
        ? (remaining / med.initialAmount).clamp(0.0, 1.0) : 0.0;
    final isLow = remaining < med.amountPerDose * med.timesPerDay * 3;
    final overDose = todayTimes > med.timesPerDay;
    final isAuto = med.doseMode == 'auto';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: const Color(0xFF534AB7).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8)),
              child: const Text('💊', style: TextStyle(fontSize: 20)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(med.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              Text('每次 ${med.amountPerDose}${med.unit} · 每日计划 ${med.timesPerDay} 次',
                  style: TextStyle(fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
            ])),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'delete') _confirmDelete(med);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'delete',
                    child: Text('删除', style: TextStyle(color: Colors.red))),
              ],
            ),
          ]),

          const SizedBox(height: 10),
          Row(children: [
            const Text('记录方式：', style: TextStyle(fontSize: 13)),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('手动'),
              selected: !isAuto,
              onSelected: (_) => _setDoseMode(med, 'manual'),
              selectedColor: const Color(0xFF534AB7).withOpacity(0.2),
            ),
            const SizedBox(width: 6),
            ChoiceChip(
              label: const Text('自动(22:00)'),
              selected: isAuto,
              onSelected: (_) => _setDoseMode(med, 'auto'),
              selectedColor: const Color(0xFF534AB7).withOpacity(0.2),
            ),
          ]),

          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('剩余：', style: TextStyle(fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                Text('${remaining.toStringAsFixed(1)}${med.unit}',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600,
                        color: isLow ? Colors.red : null)),
                if (isLow) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Text('库存不足', style: TextStyle(fontSize: 10, color: Colors.red)),
                  ),
                ],
              ]),
              const SizedBox(height: 4),
              ClipRRect(borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: percent, minHeight: 6,
                  backgroundColor: Theme.of(context).dividerColor,
                  valueColor: AlwaysStoppedAnimation(isLow ? Colors.red : const Color(0xFF534AB7)),
                )),
            ])),
          ]),

          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),

          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('今日已服：', style: TextStyle(fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
                Text('$todayTimes 次',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600,
                        color: overDose ? Colors.orange : null)),
                Text(' (${(todayTimes * med.amountPerDose).toStringAsFixed(1)}${med.unit})',
                    style: TextStyle(fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                if (overDose) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8)),
                    child: const Text('已加量', style: TextStyle(fontSize: 10, color: Colors.orange)),
                  ),
                ],
              ]),
              Text('计划 ${med.timesPerDay} 次/日 · ${isAuto ? '22:00 自动记一次' : '手动点击记录'}',
                  style: TextStyle(fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4))),
            ])),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline, size: 28),
              color: Colors.red,
              tooltip: '撤销最后一次',
              onPressed: todayTimes > 0 ? () => _removeLastManualDose(med) : null,
            ),
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                  color: const Color(0xFF534AB7).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8)),
              child: Center(child: Text('$todayTimes',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
                      color: Color(0xFF534AB7)))),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline, size: 28),
              color: const Color(0xFF1D9E75),
              tooltip: '手动加一次（可超过计划）',
              onPressed: () => _addManualDose(med),
            ),
          ]),

          if (todayEntries.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('今日服药日志', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55))),
            const SizedBox(height: 6),
            ...todayEntries.map((e) => _logTile(e, med)),
          ],

          const SizedBox(height: 8),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('历史日志（最近）', style: TextStyle(fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55))),
            children: (_recentLogs[med.id!] ?? [])
                .where((e) => !_isSameDay(e.takenAt, DateTime.now()))
                .take(15)
                .map((e) => _logTile(e, med))
                .toList(),
          ),

          const SizedBox(height: 4),
          Text('开始服药：${DateFormat("yyyy年M月d日").format(med.startDate)}',
              style: TextStyle(fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.35))),
        ],
      )),
    );
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _logTile(MedicineDoseEntry e, Medicine med) {
    final isAuto = e.source == 'auto';
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        Icon(isAuto ? Icons.schedule : Icons.touch_app,
            size: 14, color: isAuto ? const Color(0xFF378ADD) : const Color(0xFF1D9E75)),
        const SizedBox(width: 6),
        Text(DateFormat('M/d HH:mm').format(e.takenAt),
            style: const TextStyle(fontSize: 12)),
        const SizedBox(width: 8),
        Text('${e.amount.toStringAsFixed(1)}${med.unit}',
            style: TextStyle(fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: (isAuto ? const Color(0xFF378ADD) : const Color(0xFF1D9E75)).withOpacity(0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(isAuto ? '自动' : '手动',
              style: TextStyle(fontSize: 10,
                  color: isAuto ? const Color(0xFF378ADD) : const Color(0xFF1D9E75))),
        ),
      ]),
    );
  }

  void _showAddSheet() {
    final nameCtrl   = TextEditingController();
    final amountCtrl = TextEditingController();
    final doseCtrl   = TextEditingController();
    final timesCtrl  = TextEditingController(text: '1');
    String unit      = '粒';
    String doseMode  = 'manual';
    DateTime startDate = DateTime.now();
    final units = ['粒', '片', 'mg', 'ml', '支', '包', 'IU'];

    showModalBottomSheet(
      context: context, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('添加药物', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 16),
              TextField(controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '药物名称（如：信必可、阿司匹林）')),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TextField(controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: '初始总量（如：60）'))),
                const SizedBox(width: 12),
                Expanded(child: DropdownButtonFormField<String>(
                  value: unit,
                  decoration: const InputDecoration(labelText: '单位'),
                  items: units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                  onChanged: (v) => set(() => unit = v!),
                )),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TextField(controller: doseCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: '每次用量'))),
                const SizedBox(width: 12),
                Expanded(child: TextField(controller: timesCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '每日次数（计划）'))),
              ]),
              const SizedBox(height: 12),
              const Text('今日记录方式', style: TextStyle(fontSize: 13)),
              const SizedBox(height: 6),
              Row(children: [
                ChoiceChip(label: const Text('手动'), selected: doseMode == 'manual',
                    onSelected: (_) => set(() => doseMode = 'manual')),
                const SizedBox(width: 8),
                ChoiceChip(label: const Text('自动(22:00)'), selected: doseMode == 'auto',
                    onSelected: (_) => set(() => doseMode = 'auto')),
              ]),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final d = await showDatePicker(context: ctx, initialDate: startDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (d != null) set(() => startDate = d);
                },
                child: InputDecorator(
                    decoration: const InputDecoration(labelText: '开始服药日期'),
                    child: Text(DateFormat('yyyy年M月d日').format(startDate))),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  final name  = nameCtrl.text.trim();
                  final total = double.tryParse(amountCtrl.text);
                  final dose  = double.tryParse(doseCtrl.text);
                  final times = int.tryParse(timesCtrl.text);
                  if (name.isEmpty || total == null || dose == null || times == null || times < 1) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('请填写完整信息')));
                    return;
                  }
                  await _db.insertMedicine(Medicine(
                    memberId: widget.member.id!, name: name,
                    initialAmount: total, unit: unit, startDate: startDate,
                    timesPerDay: times, amountPerDose: dose, doseMode: doseMode,
                  ));
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _load();
                },
                child: const Text('保存'),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Medicine med) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('确认删除'),
      content: Text('删除 ${med.name} 及所有服药记录？'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: Colors.red))),
      ],
    ));
    if (ok == true) { await _db.deleteMedicine(med.id!); await _load(); }
  }
}
