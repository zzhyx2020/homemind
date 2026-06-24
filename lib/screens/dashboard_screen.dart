// lib/screens/dashboard_screen.dart — 首页仪表盘
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import '../database/database_helper.dart';
import '../database/medicine_scheduler.dart';
import '../database/app_data_refresh.dart';
import '../models/models.dart';
import 'navigation.dart';

class DashboardScreen extends StatefulWidget {
  final HomeTabNavigator? onNavigate;
  const DashboardScreen({super.key, this.onNavigate});
  @override State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _db = DatabaseHelper();
  List<Member> _members = [];
  List<DiaryEntry> _diaries = [];
  Map<int, HealthRecord> _latestHealth = {};
  Map<int, List<Medicine>> _medicines = {};
  Map<int, double> _remaining = {};
  bool _loading = true;

  static const _emojis = {
    '本人': '🧑', '妻子': '👩', '爸爸': '👨', '妈妈': '👩',
    '儿子': '👦', '女儿': '👧', '爷爷': '👴', '奶奶': '👵',
    '外公': '👴', '外婆': '👵', '其他': '🧑',
  };
  static const _colors = {
    '本人': Color(0xFF534AB7), '妻子': Color(0xFFD4537E),
    '爸爸': Color(0xFF378ADD), '妈妈': Color(0xFFD4537E),
    '儿子': Color(0xFF1D9E75), '女儿': Color(0xFFD85A30),
    '爷爷': Color(0xFF5F5E5A), '奶奶': Color(0xFFBA7517),
    '外公': Color(0xFF5F5E5A), '外婆': Color(0xFFBA7517),
    '其他': Color(0xFF888780),
  };

  @override void initState() {
    super.initState();
    AppDataRefresh.instance.addListener(_onDataRestored);
    _loadAll();
  }

  @override void dispose() {
    AppDataRefresh.instance.removeListener(_onDataRestored);
    super.dispose();
  }

  void _onDataRestored() {
    if (mounted) _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      await MedicineScheduler().runAutoDoseCheck();
      final members = await _db.getAllMembers();
      final diaries = await _db.getAllDiaries();
      final healthMap = <int, HealthRecord>{};
      final medMap = <int, List<Medicine>>{};
      final remainingMap = <int, double>{};
      for (final m in members) {
        final r = await _db.getLatestHealthRecord(m.id!);
        if (r != null) healthMap[m.id!] = r;
        final meds = await _db.getMedicines(m.id!);
        medMap[m.id!] = meds;
        for (final med in meds) {
          final used = await _db.getTotalUsed(med.id!);
          remainingMap[med.id!] = (med.initialAmount - used).clamp(0, double.infinity);
        }
      }
      if (mounted) setState(() {
        _members = members; _diaries = diaries;
        _latestHealth = healthMap; _medicines = medMap;
        _remaining = remainingMap;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('HomeMind')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final weekdays = ['一', '二', '三', '四', '五', '六', '日'];
    final now = DateTime.now();
    final weekday = weekdays[now.weekday - 1];
    final dateStr = '${now.year}年${now.month}月${now.day}日 周$weekday';
    final totalMeds = _medicines.values.fold<int>(0, (s, l) => s + l.length);

    return Scaffold(
      appBar: AppBar(
        title: const Text('HomeMind'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: _loadAll),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          // ── 顶部卡片 ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF534AB7), Color(0xFF7F77DD)]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(dateStr, style: const TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 4),
              const Text('家庭健康管理', style: TextStyle(color: Colors.white,
                  fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Row(children: [
                _statChip('${_members.length}', '位成员'),
                const SizedBox(width: 10),
                _statChip('${_diaries.length}', '篇日记'),
                const SizedBox(width: 10),
                _statChip('$totalMeds', '种药物'),
              ]),
            ]),
          ),

          const SizedBox(height: 20),
          GestureDetector(
            onTap: () => widget.onNavigate?.call(1),
            child: _sectionTitle('家庭成员', Icons.people_outline),
          ),
          const SizedBox(height: 8),
          _members.isEmpty
              ? _emptyCard('还没有家庭成员，请到「成员」页面添加')
              : SizedBox(height: 100, child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _members.length,
                  itemBuilder: (_, i) => _memberChip(_members[i]),
                )),

          const SizedBox(height: 20),
          GestureDetector(
            onTap: () {
              Member? target;
              for (final m in _members) {
                if (_latestHealth.containsKey(m.id)) { target = m; break; }
              }
              target ??= _members.isNotEmpty ? _members.first : null;
              if (target != null) {
                widget.onNavigate?.call(2,
                    health: HealthNavigation(memberId: target.id!, tabIndex: 0));
              } else {
                widget.onNavigate?.call(2);
              }
            },
            child: _sectionTitle('健康摘要', Icons.favorite_outline),
          ),
          const SizedBox(height: 8),
          _latestHealth.isEmpty
              ? _emptyCard('还没有健康记录')
              : Column(children: _members
                  .where((m) => _latestHealth.containsKey(m.id))
                  .map((m) => _healthCard(m, _latestHealth[m.id!]!))
                  .toList()),

          if (_medicines.values.any((l) => l.isNotEmpty)) ...[
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () {
                for (final m in _members) {
                  if ((_medicines[m.id!] ?? []).isNotEmpty) {
                    widget.onNavigate?.call(2,
                        health: HealthNavigation(memberId: m.id!, tabIndex: 2));
                    return;
                  }
                }
              },
              child: _sectionTitle('今日药物', Icons.medication_outlined),
            ),
            const SizedBox(height: 8),
            for (final m in _members)
              for (final med in (_medicines[m.id!] ?? []))
                _medicineTodayCard(m, med),
          ],

          const SizedBox(height: 20),
          GestureDetector(
            onTap: () => widget.onNavigate?.call(3),
            child: _sectionTitle('最近日记', Icons.book_outlined),
          ),
          const SizedBox(height: 8),
          _diaries.isEmpty
              ? _emptyCard('还没有日记')
              : Column(children: _diaries.take(3).map(_diaryCard).toList()),

          const SizedBox(height: 80),
        ]),
      ),
    );
  }

  Widget _statChip(String value, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Text(value, style: const TextStyle(color: Colors.white,
          fontSize: 15, fontWeight: FontWeight.w700)),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
    ]),
  );

  Widget _sectionTitle(String title, IconData icon) => Row(children: [
    Icon(icon, size: 18, color: const Color(0xFF534AB7)),
    const SizedBox(width: 8),
    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
  ]);

  Widget _emptyCard(String msg) => Card(child: Padding(
    padding: const EdgeInsets.all(20),
    child: Center(child: Text(msg,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
            fontSize: 13))),
  ));

  Widget _memberChip(Member m) {
    final color = _colors[m.relation] ?? const Color(0xFF888780);
    final emoji = _emojis[m.relation] ?? '🧑';
    return GestureDetector(
      onTap: () => widget.onNavigate?.call(1),
      child: Container(width: 76, margin: const EdgeInsets.only(right: 12),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          CircleAvatar(radius: 28, backgroundColor: color.withOpacity(0.15),
              child: Text(emoji, style: const TextStyle(fontSize: 26))),
          const SizedBox(height: 6),
          Text(m.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis),
          Text('${m.age}岁', style: TextStyle(fontSize: 11,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
        ]),
      ),
    );
  }

  Widget _healthCard(Member m, HealthRecord r) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => widget.onNavigate?.call(2,
          health: HealthNavigation(memberId: m.id!, tabIndex: 0)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Text(_emojis[m.relation] ?? '🧑', style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.name, style: const TextStyle(fontWeight: FontWeight.w500)),
            Text('${r.recordDate.month}月${r.recordDate.day}日',
                style: TextStyle(fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.45))),
          ])),
          Wrap(spacing: 6, children: [
            if (r.weight != null) _miniPill('${r.weight!.toStringAsFixed(1)}kg'),
            if (r.bloodSugar != null) _miniPill('糖${r.bloodSugar!.toStringAsFixed(1)}'),
            if (r.bloodPressureHigh != null)
              _miniPill('压${r.bloodPressureHigh}/${r.bloodPressureLow}'),
          ]),
        ]),
      ),
    ),
  );

  Widget _miniPill(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: const Color(0xFF534AB7).withOpacity(0.1),
        borderRadius: BorderRadius.circular(6)),
    child: Text(text, style: const TextStyle(fontSize: 11,
        color: Color(0xFF534AB7), fontWeight: FontWeight.w500)),
  );

  Widget _medicineTodayCard(Member m, Medicine med) {
    return FutureBuilder<MedicineDoseLog?>(
      future: _db.getDoseLogForDate(med.id!, DateTime.now()),
      builder: (ctx, snap) {
        final todayTimes = snap.data?.actualTimes ?? 0;
        final done = todayTimes >= med.timesPerDay;
        final remaining = _remaining[med.id!] ?? med.initialAmount;
        return Card(margin: const EdgeInsets.only(bottom: 6), child: ListTile(
          onTap: () => widget.onNavigate?.call(2,
              health: HealthNavigation(memberId: m.id!, tabIndex: 2)),
          leading: Text(_emojis[m.relation] ?? '🧑', style: const TextStyle(fontSize: 22)),
          title: Text('${m.name} · ${med.name}'),
          subtitle: Text('今日 $todayTimes/${med.timesPerDay} 次 · 剩余约${remaining.toStringAsFixed(0)}${med.unit}'),
          trailing: done
              ? const Icon(Icons.check_circle, color: Color(0xFF1D9E75))
              : const Icon(Icons.circle_outlined, color: Colors.orange),
        ));
      },
    );
  }

  Widget _diaryCard(DiaryEntry entry) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => widget.onNavigate?.call(3),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(entry.title,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15))),
            Text('${entry.entryDate.month}月${entry.entryDate.day}日',
                style: TextStyle(fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.45))),
          ]),
          if (entry.mood != null) ...[const SizedBox(height: 4),
            Text(entry.mood!, style: const TextStyle(fontSize: 13))],
          const SizedBox(height: 6),
          Text(entry.content, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.65), height: 1.5)),
          if (entry.photoPaths.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(height: 56, child: ListView.builder(
              scrollDirection: Axis.horizontal, itemCount: entry.photoPaths.length,
              itemBuilder: (_, i) => Padding(padding: const EdgeInsets.only(right: 6),
                child: ClipRRect(borderRadius: BorderRadius.circular(6),
                  child: Image.file(File(entry.photoPaths[i]),
                      width: 56, height: 56, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(width: 56, height: 56,
                          color: Theme.of(context).colorScheme.surface,
                          child: const Icon(Icons.image_outlined, size: 20))))),
            )),
          ],
        ]),
      ),
    ),
  );
}
