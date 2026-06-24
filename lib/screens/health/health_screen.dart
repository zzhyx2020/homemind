// lib/screens/health/health_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../database/app_data_refresh.dart';
import '../../models/models.dart';
import '../navigation.dart';
import 'health_chart_screen.dart';
import '../medical/medical_report_screen.dart';
import '../medical/medicine_screen.dart';

class HealthScreen extends StatefulWidget {
  final HealthNavigation? initialNavigation;
  const HealthScreen({super.key, this.initialNavigation});

  @override
  HealthScreenState createState() => HealthScreenState();
}

class HealthScreenState extends State<HealthScreen> with SingleTickerProviderStateMixin {
  final _db = DatabaseHelper();
  List<Member> _members = [];
  int _selectedMemberIndex = 0;
  List<HealthRecord> _records = [];
  late TabController _tabCtrl;
  final _medicineKey = GlobalKey<MedicineScreenState>();
  final _medicalKey = GlobalKey<MedicalReportScreenState>();

  @override void initState() {
    super.initState();
    AppDataRefresh.instance.addListener(_onDataRestored);
    _tabCtrl = TabController(length: 3, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging) setState(() {});
    });
    _loadData().then((_) {
      if (widget.initialNavigation != null) {
        applyNavigation(widget.initialNavigation!);
      }
    });
  }

  void _onDataRestored() {
    if (!mounted) return;
    setState(() => _selectedMemberIndex = 0);
    _loadData();
  }

  @override void dispose() {
    AppDataRefresh.instance.removeListener(_onDataRestored);
    _tabCtrl.dispose();
    super.dispose();
  }

  void applyNavigation(HealthNavigation nav) {
    final idx = _members.indexWhere((m) => m.id == nav.memberId);
    if (idx >= 0) {
      setState(() => _selectedMemberIndex = idx);
      _loadRecords();
    }
    if (nav.tabIndex >= 0 && nav.tabIndex < 3) {
      _tabCtrl.animateTo(nav.tabIndex);
    }
  }

  Future<void> _loadData() async {
    final members = await _db.getAllMembers();
    if (mounted) {
      if (members.isNotEmpty && _selectedMemberIndex >= members.length) {
        _selectedMemberIndex = 0;
      }
      setState(() => _members = members);
      if (members.isNotEmpty) {
        await _loadRecords();
        _medicalKey.currentState?.reload();
        _medicineKey.currentState?.reload();
      }
    }
  }

  Future<void> _loadRecords() async {
    if (_members.isEmpty) return;
    final records = await _db.getHealthRecords(_members[_selectedMemberIndex].id!);
    if (mounted) setState(() => _records = records);
  }

  Member? get _currentMember => _members.isEmpty ? null : _members[_selectedMemberIndex];

  void _onFabPressed() {
    switch (_tabCtrl.index) {
      case 0:
        _showAddHealthSheet();
        break;
      case 1:
        _medicalKey.currentState?.showAddSheet();
        break;
      case 2:
        _medicineKey.currentState?.showAddSheet();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final showFab = _members.isNotEmpty && _tabCtrl.index <= 2;

    return Scaffold(
      appBar: AppBar(
        title: const Text('健康管理'),
        actions: [
          if (_currentMember != null && _tabCtrl.index == 0)
            IconButton(icon: const Icon(Icons.show_chart, color: Colors.white),
                tooltip: '趋势图',
                onPressed: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => HealthChartScreen(member: _currentMember!)))),
        ],
        bottom: TabBar(
          controller: _tabCtrl,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(text: '记录'),
            Tab(text: '医疗档案'),
            Tab(text: '药物管理'),
          ],
        ),
      ),
      body: Column(children: [
        if (_members.isNotEmpty)
          SizedBox(height: 52, child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            itemCount: _members.length,
            itemBuilder: (_, i) {
              final sel = i == _selectedMemberIndex;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () { setState(() => _selectedMemberIndex = i); _loadRecords(); },
                  child: Chip(label: Text(_members[i].name),
                    backgroundColor: sel ? const Color(0xFF534AB7) : null,
                    labelStyle: TextStyle(color: sel ? Colors.white : null,
                        fontWeight: sel ? FontWeight.w500 : FontWeight.normal)),
                ),
              );
            },
          )),

        Expanded(child: _members.isEmpty
            ? const Center(child: Text('请先在「成员」页面添加家庭成员'))
            : TabBarView(controller: _tabCtrl, children: [
                _buildRecordsTab(),
                MedicalReportScreen(key: _medicalKey, member: _currentMember!),
                MedicineScreen(key: _medicineKey, member: _currentMember!),
              ])),
      ]),
      floatingActionButton: showFab
          ? FloatingActionButton(
              onPressed: _onFabPressed,
              backgroundColor: const Color(0xFF534AB7),
              foregroundColor: Colors.white,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildRecordsTab() {
    return Column(children: [
      if (_records.isNotEmpty) _buildLatestCard(_records.first),
      Expanded(
        child: _records.isEmpty
            ? const Center(child: Text('还没有健康记录'))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                itemCount: _records.length,
                itemBuilder: (_, i) => _buildRecordTile(_records[i])),
      ),
    ]);
  }

  Widget _buildLatestCard(HealthRecord r) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('最新记录 · ${DateFormat("yyyy年M月d日").format(r.recordDate)}',
                style: TextStyle(fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (r.height != null) _pill('身高', '${r.height!.toStringAsFixed(1)}cm'),
              if (r.weight != null) _pill('体重', '${r.weight!.toStringAsFixed(1)}kg'),
              if (r.bmi != null) _pill('BMI', r.bmi!.toStringAsFixed(1),
                  sub: r.bmiLabel, color: _bmiColor(r.bmi!)),
              if (r.bloodSugar != null) _pill('血糖', '${r.bloodSugar!.toStringAsFixed(1)}', sub: 'mmol/L'),
              if (r.bloodPressureHigh != null && r.bloodPressureLow != null)
                _pill('血压', '${r.bloodPressureHigh}/${r.bloodPressureLow}', sub: 'mmHg'),
            ]),
            if (r.diet != null && r.diet!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.restaurant_outlined, size: 14),
                const SizedBox(width: 4),
                Expanded(child: Text(r.diet!, style: const TextStyle(fontSize: 13))),
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _pill(String label, String value, {String? sub, Color? color}) {
    final c = color ?? const Color(0xFF534AB7);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: c.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Column(children: [
        Text(label, style: TextStyle(fontSize: 10, color: c.withOpacity(0.8))),
        Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c)),
        if (sub != null) Text(sub, style: TextStyle(fontSize: 10, color: c.withOpacity(0.7))),
      ]),
    );
  }

  Color _bmiColor(double bmi) {
    if (bmi < 18.5) return const Color(0xFF378ADD);
    if (bmi < 24.0) return const Color(0xFF1D9E75);
    if (bmi < 28.0) return const Color(0xFFBA7517);
    return const Color(0xFFD85A30);
  }

  Widget _buildRecordTile(HealthRecord r) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(DateFormat('yyyy年M月d日').format(r.recordDate),
            style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text([
          if (r.height != null) '身高 ${r.height!.toStringAsFixed(1)}cm',
          if (r.weight != null) '体重 ${r.weight!.toStringAsFixed(1)}kg',
          if (r.bloodSugar != null) '血糖 ${r.bloodSugar!.toStringAsFixed(1)}',
          if (r.bloodPressureHigh != null) '血压 ${r.bloodPressureHigh}/${r.bloodPressureLow}',
        ].join(' · ')),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, size: 20),
          onPressed: () async { await _db.deleteHealthRecord(r.id!); _loadRecords(); },
        ),
      ),
    );
  }

  void _showAddHealthSheet() {
    final heightCtrl = TextEditingController();
    final weightCtrl = TextEditingController();
    final sugarCtrl  = TextEditingController();
    final bpHighCtrl = TextEditingController();
    final bpLowCtrl  = TextEditingController();
    final dietCtrl   = TextEditingController();
    DateTime date    = DateTime.now();

    showModalBottomSheet(
      context: context, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SingleChildScrollView(
          padding: EdgeInsets.only(left: 20, right: 20, top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('添加记录 - ${_members[_selectedMemberIndex].name}',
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
            Row(children: [
              Expanded(child: TextField(controller: heightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: '身高 (cm)'))),
              const SizedBox(width: 12),
              Expanded(child: TextField(controller: weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: '体重 (kg)'))),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: sugarCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: '血糖 (mmol/L)'))),
              const SizedBox(width: 12),
              Expanded(child: Row(children: [
                Expanded(child: TextField(controller: bpHighCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '收缩压'))),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Text('/', style: TextStyle(fontSize: 18))),
                Expanded(child: TextField(controller: bpLowCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '舒张压'))),
              ])),
            ]),
            const SizedBox(height: 12),
            TextField(controller: dietCtrl, maxLines: 2,
                decoration: const InputDecoration(
                    labelText: '饮食记录（可选）', hintText: '早餐：燕麦粥；午餐：...')),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                final height = double.tryParse(heightCtrl.text);
                final weight = double.tryParse(weightCtrl.text);
                final sugar  = double.tryParse(sugarCtrl.text);
                final bpHigh = int.tryParse(bpHighCtrl.text);
                final bpLow  = int.tryParse(bpLowCtrl.text);
                if (height == null && weight == null && sugar == null && bpHigh == null) return;
                await _db.insertHealthRecord(HealthRecord(
                  memberId: _members[_selectedMemberIndex].id!,
                  height: height, weight: weight, bloodSugar: sugar,
                  bloodPressureHigh: bpHigh, bloodPressureLow: bpLow,
                  diet: dietCtrl.text.trim().isEmpty ? null : dietCtrl.text.trim(),
                  recordDate: date,
                ));
                if (ctx.mounted) Navigator.pop(ctx);
                _loadRecords();
              },
              child: const Text('保存'),
            ),
          ]),
        ),
      ),
    );
  }
}
