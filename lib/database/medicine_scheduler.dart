import 'database_helper.dart';
import '../models/models.dart';

/// 自动服药：每天 22:00 后为 auto 模式药物补记一次
class MedicineScheduler {
  static final MedicineScheduler _instance = MedicineScheduler._internal();
  factory MedicineScheduler() => _instance;
  MedicineScheduler._internal();

  final _db = DatabaseHelper();

  Future<void> runAutoDoseCheck() async {
    final now = DateTime.now();
    if (now.hour < 22) return;

    final members = await _db.getAllMembers();
    for (final member in members) {
      final meds = await _db.getMedicines(member.id!);
      for (final med in meds) {
        if (med.doseMode != 'auto') continue;
        final hasAuto = await _db.hasAutoDoseToday(med.id!);
        if (!hasAuto) {
          await _db.insertDoseEntry(MedicineDoseEntry(
            medicineId: med.id!,
            takenAt: DateTime(now.year, now.month, now.day, 22, 0),
            source: 'auto',
            amount: med.amountPerDose,
          ));
        }
      }
    }
  }
}
