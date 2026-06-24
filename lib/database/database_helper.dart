// lib/database/database_helper.dart
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/models.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _db;
  Future<Database> get database async { _db ??= await _initDatabase(); return _db!; }

  Future<Database> _initDatabase() async {
    final path = join(await getDatabasesPath(), 'homemind.db');
    return openDatabase(path, version: 3, onCreate: _onCreate, onUpgrade: _onUpgrade);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''CREATE TABLE members (
      id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
      relation TEXT NOT NULL, birthday TEXT NOT NULL,
      avatar_path TEXT, notes TEXT)''');

    await db.execute('''CREATE TABLE health_records (
      id INTEGER PRIMARY KEY AUTOINCREMENT, member_id INTEGER NOT NULL,
      height REAL, weight REAL, blood_sugar REAL,
      blood_pressure_high INTEGER, blood_pressure_low INTEGER,
      diet TEXT, record_date TEXT NOT NULL, notes TEXT,
      FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE)''');

    await db.execute('''CREATE TABLE medical_reports (
      id INTEGER PRIMARY KEY AUTOINCREMENT, member_id INTEGER NOT NULL,
      title TEXT NOT NULL, type TEXT NOT NULL,
      report_date TEXT NOT NULL, file_paths TEXT, notes TEXT,
      FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE)''');

    await db.execute('''CREATE TABLE medicines (
      id INTEGER PRIMARY KEY AUTOINCREMENT, member_id INTEGER NOT NULL,
      name TEXT NOT NULL, initial_amount REAL NOT NULL, unit TEXT NOT NULL,
      start_date TEXT NOT NULL, times_per_day INTEGER NOT NULL,
      amount_per_dose REAL NOT NULL, dose_mode TEXT NOT NULL DEFAULT 'manual',
      notes TEXT,
      FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE CASCADE)''');

    await db.execute('''CREATE TABLE medicine_dose_entries (
      id INTEGER PRIMARY KEY AUTOINCREMENT, medicine_id INTEGER NOT NULL,
      taken_at TEXT NOT NULL, source TEXT NOT NULL, amount REAL NOT NULL,
      FOREIGN KEY (medicine_id) REFERENCES medicines(id) ON DELETE CASCADE)''');

    await db.execute('''CREATE TABLE medicine_dose_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT, medicine_id INTEGER NOT NULL,
      log_date TEXT NOT NULL, actual_times INTEGER NOT NULL,
      actual_amount REAL NOT NULL,
      FOREIGN KEY (medicine_id) REFERENCES medicines(id) ON DELETE CASCADE)''');

    await db.execute('''CREATE TABLE diary_entries (
      id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL,
      content TEXT NOT NULL, entry_date TEXT NOT NULL,
      mood TEXT, photo_paths TEXT)''');

    await db.execute('''CREATE TABLE password_entries (
      id INTEGER PRIMARY KEY AUTOINCREMENT, category TEXT NOT NULL,
      title TEXT NOT NULL, username TEXT NOT NULL,
      encrypted_password TEXT NOT NULL, notes TEXT, updated_at TEXT NOT NULL)''');
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    if (oldV < 2) {
      // 为旧版健康记录表添加新字段
      try { await db.execute('ALTER TABLE health_records ADD COLUMN blood_sugar REAL'); } catch(_) {}
      try { await db.execute('ALTER TABLE health_records ADD COLUMN blood_pressure_high INTEGER'); } catch(_) {}
      try { await db.execute('ALTER TABLE health_records ADD COLUMN blood_pressure_low INTEGER'); } catch(_) {}
      try { await db.execute('ALTER TABLE health_records ADD COLUMN diet TEXT'); } catch(_) {}
      // 新表
      await db.execute('''CREATE TABLE IF NOT EXISTS medical_reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT, member_id INTEGER NOT NULL,
        title TEXT NOT NULL, type TEXT NOT NULL,
        report_date TEXT NOT NULL, file_paths TEXT, notes TEXT)''');
      await db.execute('''CREATE TABLE IF NOT EXISTS medicines (
        id INTEGER PRIMARY KEY AUTOINCREMENT, member_id INTEGER NOT NULL,
        name TEXT NOT NULL, initial_amount REAL NOT NULL, unit TEXT NOT NULL,
        start_date TEXT NOT NULL, times_per_day INTEGER NOT NULL,
        amount_per_dose REAL NOT NULL, notes TEXT)''');
      await db.execute('''CREATE TABLE IF NOT EXISTS medicine_dose_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT, medicine_id INTEGER NOT NULL,
        log_date TEXT NOT NULL, actual_times INTEGER NOT NULL,
        actual_amount REAL NOT NULL)''');
    }
    if (oldV < 3) {
      try { await db.execute("ALTER TABLE medicines ADD COLUMN dose_mode TEXT NOT NULL DEFAULT 'manual'"); } catch (_) {}
      await db.execute('''CREATE TABLE IF NOT EXISTS medicine_dose_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT, medicine_id INTEGER NOT NULL,
        taken_at TEXT NOT NULL, source TEXT NOT NULL, amount REAL NOT NULL)''');
      // 将旧汇总记录迁移为明细
      final oldLogs = await db.query('medicine_dose_logs');
      for (final row in oldLogs) {
        final medId = row['medicine_id'] as int;
        final times = row['actual_times'] as int;
        final amount = (row['actual_amount'] as num).toDouble();
        final perDose = times > 0 ? amount / times : amount;
        final logDate = DateTime.parse(row['log_date'] as String);
        for (var i = 0; i < times; i++) {
          await db.insert('medicine_dose_entries', {
            'medicine_id': medId,
            'taken_at': logDate.add(Duration(hours: 8 + i * 4)).toIso8601String(),
            'source': 'manual',
            'amount': perDose,
          });
        }
      }
    }
  }

  // ══ Members ══
  Future<int> insertMember(Member m) async =>
      (await database).insert('members', m.toMap()..remove('id'));
  Future<List<Member>> getAllMembers() async =>
      ((await database).query('members', orderBy: 'id ASC')).then((l) => l.map(Member.fromMap).toList());
  Future<Member?> getMemberById(int id) async {
    final r = await (await database).query('members', where: 'id=?', whereArgs: [id]);
    return r.isEmpty ? null : Member.fromMap(r.first);
  }
  Future<int> updateMember(Member m) async =>
      (await database).update('members', m.toMap(), where: 'id=?', whereArgs: [m.id]);
  Future<int> deleteMember(int id) async {
    final db = await database;
    await db.delete('health_records', where: 'member_id=?', whereArgs: [id]);
    await db.delete('medical_reports', where: 'member_id=?', whereArgs: [id]);
    await db.delete('medicines', where: 'member_id=?', whereArgs: [id]);
    return db.delete('members', where: 'id=?', whereArgs: [id]);
  }

  // ══ Health ══
  Future<int> insertHealthRecord(HealthRecord r) async =>
      (await database).insert('health_records', r.toMap()..remove('id'));
  Future<List<HealthRecord>> getHealthRecords(int memberId) async =>
      ((await database).query('health_records', where: 'member_id=?',
          whereArgs: [memberId], orderBy: 'record_date DESC'))
          .then((l) => l.map(HealthRecord.fromMap).toList());
  Future<HealthRecord?> getLatestHealthRecord(int memberId) async {
    final r = await (await database).query('health_records',
        where: 'member_id=?', whereArgs: [memberId],
        orderBy: 'record_date DESC', limit: 1);
    return r.isEmpty ? null : HealthRecord.fromMap(r.first);
  }
  Future<int> deleteHealthRecord(int id) async =>
      (await database).delete('health_records', where: 'id=?', whereArgs: [id]);

  // ══ Medical Reports ══
  Future<int> insertMedicalReport(MedicalReport r) async =>
      (await database).insert('medical_reports', r.toMap()..remove('id'));
  Future<List<MedicalReport>> getMedicalReports(int memberId) async =>
      ((await database).query('medical_reports', where: 'member_id=?',
          whereArgs: [memberId], orderBy: 'report_date DESC'))
          .then((l) => l.map(MedicalReport.fromMap).toList());
  Future<int> deleteMedicalReport(int id) async =>
      (await database).delete('medical_reports', where: 'id=?', whereArgs: [id]);

  // ══ Medicines ══
  Future<int> insertMedicine(Medicine m) async =>
      (await database).insert('medicines', m.toMap()..remove('id'));
  Future<List<Medicine>> getMedicines(int memberId) async =>
      ((await database).query('medicines', where: 'member_id=?',
          whereArgs: [memberId], orderBy: 'name ASC'))
          .then((l) => l.map(Medicine.fromMap).toList());
  Future<int> updateMedicine(Medicine m) async =>
      (await database).update('medicines', m.toMap(), where: 'id=?', whereArgs: [m.id]);
  Future<int> deleteMedicine(int id) async {
    await (await database).delete('medicine_dose_entries', where: 'medicine_id=?', whereArgs: [id]);
    await (await database).delete('medicine_dose_logs', where: 'medicine_id=?', whereArgs: [id]);
    return (await database).delete('medicines', where: 'id=?', whereArgs: [id]);
  }

  // ══ Dose Entries ══
  Future<int> insertDoseEntry(MedicineDoseEntry entry) async =>
      (await database).insert('medicine_dose_entries', entry.toMap()..remove('id'));

  Future<int> deleteDoseEntry(int id) async =>
      (await database).delete('medicine_dose_entries', where: 'id=?', whereArgs: [id]);

  Future<List<MedicineDoseEntry>> getDoseEntriesForDate(int medicineId, DateTime date) async {
    final dateStr = date.toIso8601String().substring(0, 10);
    final rows = await (await database).query('medicine_dose_entries',
        where: "medicine_id=? AND substr(taken_at,1,10)=?",
        whereArgs: [medicineId, dateStr],
        orderBy: 'taken_at ASC');
    return rows.map(MedicineDoseEntry.fromMap).toList();
  }

  Future<List<MedicineDoseEntry>> getDoseEntries(int medicineId, {int limit = 100}) async {
    final rows = await (await database).query('medicine_dose_entries',
        where: 'medicine_id=?', whereArgs: [medicineId],
        orderBy: 'taken_at DESC', limit: limit);
    return rows.map(MedicineDoseEntry.fromMap).toList();
  }

  Future<int> getTodayDoseCount(int medicineId) async {
    final entries = await getDoseEntriesForDate(medicineId, DateTime.now());
    return entries.length;
  }

  Future<bool> hasAutoDoseToday(int medicineId) async {
    final dateStr = DateTime.now().toIso8601String().substring(0, 10);
    final rows = await (await database).query('medicine_dose_entries',
        where: "medicine_id=? AND substr(taken_at,1,10)=? AND source='auto'",
        whereArgs: [medicineId, dateStr]);
    return rows.isNotEmpty;
  }

  Future<double> getTotalUsed(int medicineId) async {
    final db = await database;
    final rows = await db.rawQuery(
        'SELECT COALESCE(SUM(amount), 0) AS total FROM medicine_dose_entries WHERE medicine_id=?',
        [medicineId]);
    return (rows.first['total'] as num).toDouble();
  }

  /// 兼容旧接口：返回当日汇总
  Future<MedicineDoseLog?> getDoseLogForDate(int medicineId, DateTime date) async {
    final entries = await getDoseEntriesForDate(medicineId, date);
    if (entries.isEmpty) return null;
    return MedicineDoseLog(
      medicineId: medicineId,
      logDate: date,
      actualTimes: entries.length,
      actualAmount: entries.fold<double>(0, (s, e) => s + e.amount),
    );
  }

  // ══ Dose Logs (legacy) ══
  Future<int> upsertDoseLog(MedicineDoseLog log) async {
    final db = await database;
    final dateStr = log.logDate.toIso8601String().substring(0, 10);
    final existing = await db.query('medicine_dose_logs',
        where: "medicine_id=? AND substr(log_date,1,10)=?",
        whereArgs: [log.medicineId, dateStr]);
    if (existing.isEmpty) {
      return db.insert('medicine_dose_logs', log.toMap()..remove('id'));
    } else {
      return db.update('medicine_dose_logs', log.toMap(),
          where: 'id=?', whereArgs: [existing.first['id']]);
    }
  }

  Future<List<MedicineDoseLog>> getAllDoseLogs(int medicineId) async =>
      ((await database).query('medicine_dose_logs',
          where: 'medicine_id=?', whereArgs: [medicineId],
          orderBy: 'log_date ASC'))
          .then((l) => l.map(MedicineDoseLog.fromMap).toList());

  // ══ Diary ══
  Future<int> insertDiary(DiaryEntry e) async =>
      (await database).insert('diary_entries', e.toMap()..remove('id'));
  Future<List<DiaryEntry>> getAllDiaries() async =>
      ((await database).query('diary_entries', orderBy: 'entry_date DESC'))
          .then((l) => l.map(DiaryEntry.fromMap).toList());
  Future<int> updateDiary(DiaryEntry e) async =>
      (await database).update('diary_entries', e.toMap(), where: 'id=?', whereArgs: [e.id]);
  Future<int> deleteDiary(int id) async =>
      (await database).delete('diary_entries', where: 'id=?', whereArgs: [id]);

  // ══ Passwords ══
  Future<int> insertPassword(PasswordEntry e) async =>
      (await database).insert('password_entries', e.toMap()..remove('id'));
  Future<List<PasswordEntry>> getAllPasswords() async =>
      ((await database).query('password_entries', orderBy: 'category, title'))
          .then((l) => l.map(PasswordEntry.fromMap).toList());
  Future<int> updatePassword(PasswordEntry e) async =>
      (await database).update('password_entries', e.toMap(), where: 'id=?', whereArgs: [e.id]);
  Future<int> deletePassword(int id) async =>
      (await database).delete('password_entries', where: 'id=?', whereArgs: [id]);

  /// 清空所有用户数据（导入恢复前使用，不影响密码箱主密码等安全存储）
  Future<void> clearAllUserData(Transaction txn) async {
    await txn.delete('medicine_dose_entries');
    await txn.delete('medicine_dose_logs');
    await txn.delete('medicines');
    await txn.delete('medical_reports');
    await txn.delete('health_records');
    await txn.delete('members');
    await txn.delete('diary_entries');
    await txn.delete('password_entries');
    await txn.rawDelete('''DELETE FROM sqlite_sequence WHERE name IN (
      'members', 'health_records', 'medical_reports', 'medicines',
      'medicine_dose_entries', 'medicine_dose_logs', 'diary_entries', 'password_entries'
    )''');
  }

  Future<T> runInTransaction<T>(Future<T> Function(Transaction txn) action) async {
    return (await database).transaction(action);
  }
}
