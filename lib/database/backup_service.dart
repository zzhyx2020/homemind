// lib/database/backup_service.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:intl/intl.dart';
import 'backup_paths.dart';
import 'database_helper.dart';
import '../models/models.dart';

class BackupService {
  static final BackupService _instance = BackupService._internal();
  factory BackupService() => _instance;
  BackupService._internal();

  final _db = DatabaseHelper();

  Future<String> getBackupDirectoryPath() => BackupPaths.displayPath();

  Future<String> exportBackup({required String backupPassword}) async {
    final members   = await _db.getAllMembers();
    final diaries   = await _db.getAllDiaries();
    final passwords = await _db.getAllPasswords();

    final healthMap = <int, List<Map<String, dynamic>>>{};
    final medicalMap = <int, List<Map<String, dynamic>>>{};
    final medicineMap = <int, List<Map<String, dynamic>>>{};
    final doseMap = <int, List<Map<String, dynamic>>>{};

    for (final m in members) {
      final id = m.id!;
      healthMap[id] = (await _db.getHealthRecords(id)).map((r) => r.toMap()).toList();
      medicalMap[id] = (await _db.getMedicalReports(id)).map((r) => r.toMap()).toList();
      final meds = await _db.getMedicines(id);
      medicineMap[id] = meds.map((med) => med.toMap()).toList();
      for (final med in meds) {
        doseMap[med.id!] = (await _db.getDoseEntries(med.id!, limit: 10000))
            .map((e) => e.toMap()).toList();
      }
    }

    final payload = jsonEncode({
      'version':    2,
      'exportedAt': DateTime.now().toIso8601String(),
      'members':    members.map((m) => m.toMap()).toList(),
      'health':     healthMap.map((k, v) => MapEntry(k.toString(), v)),
      'medical':    medicalMap.map((k, v) => MapEntry(k.toString(), v)),
      'medicines':  medicineMap.map((k, v) => MapEntry(k.toString(), v)),
      'doseEntries': doseMap.map((k, v) => MapEntry(k.toString(), v)),
      'diaries':    diaries.map((d) => d.toMap()).toList(),
      'passwords':  passwords.map((p) => p.toMap()).toList(),
    });

    final encrypted = _encryptWithPassword(payload, backupPassword);
    final backupDir = await BackupPaths.getBackupDirectory();
    final fileName = 'homemind_${DateFormat("yyyyMMdd_HHmm").format(DateTime.now())}.fambak';
    final file = File('${backupDir.path}/$fileName');
    await file.writeAsString(encrypted);
    return file.path;
  }

  Future<Map<String, int>> importBackup({
    required String filePath,
    required String backupPassword,
  }) async {
    final file      = File(filePath);
    final encrypted = await file.readAsString();
    final payload   = _decryptWithPassword(encrypted, backupPassword);
    final Map<String, dynamic> data = jsonDecode(payload);
    final version = _asInt(data['version'] ?? 1);

    final membersData   = _asMapList(data['members']);
    final healthData    = _normalizeKeyedRecords(data['health'], membersData, memberIdField: 'member_id');
    final diariesData   = _asMapList(data['diaries']);
    final passwordsData = _asMapList(data['passwords']);
    final medicalData   = _normalizeKeyedRecords(data['medical'], membersData, memberIdField: 'member_id');
    final medicinesData = _normalizeKeyedRecords(data['medicines'], membersData, memberIdField: 'member_id');
    final doseData      = _normalizeKeyedRecords(
      data['doseEntries'] ?? (version < 2 ? data['dose_logs'] : null),
      membersData,
    );

    return _db.runInTransaction((txn) async {
      await _db.clearAllUserData(txn);

      int memberCount = 0, healthCount = 0, diaryCount = 0, passwordCount = 0;
      int medicalCount = 0, medicineCount = 0, doseCount = 0;

      final memberIdMap = <int, int>{};
      for (final m in membersData) {
        final oldId = _asInt(m['id']);
        final map = Member(
          name: m['name'] as String, relation: m['relation'] as String,
          birthday: DateTime.parse(m['birthday'] as String),
          avatarPath: m['avatar_path'] as String?, notes: m['notes'] as String?,
        ).toMap()..remove('id');
        final newId = await txn.insert('members', map);
        memberIdMap[oldId] = newId;
        memberCount++;
      }

      for (final entry in healthData.entries) {
        final newMemberId = memberIdMap[int.parse(entry.key)];
        if (newMemberId == null) continue;
        for (final r in _asMapList(entry.value)) {
          final map = HealthRecord(
            memberId: newMemberId,
            height: (r['height'] as num?)?.toDouble(),
            weight: (r['weight'] as num?)?.toDouble(),
            bloodSugar: (r['blood_sugar'] as num?)?.toDouble(),
            bloodPressureHigh: r['blood_pressure_high'] as int?,
            bloodPressureLow: r['blood_pressure_low'] as int?,
            diet: r['diet'] as String?,
            recordDate: DateTime.parse(r['record_date']),
            notes: r['notes'],
          ).toMap()..remove('id');
          await txn.insert('health_records', map);
          healthCount++;
        }
      }

      final medicineIdMap = <int, int>{};
      if (medicinesData.isNotEmpty) {
        for (final entry in medicinesData.entries) {
          final newMemberId = memberIdMap[int.parse(entry.key)];
          if (newMemberId == null) continue;
          for (final med in _asMapList(entry.value)) {
            final oldMedId = _asInt(med['id']);
            final map = Medicine(
              memberId: newMemberId,
              name: med['name'],
              initialAmount: (med['initial_amount'] as num).toDouble(),
              unit: med['unit'],
              startDate: DateTime.parse(med['start_date']),
              timesPerDay: med['times_per_day'] as int,
              amountPerDose: (med['amount_per_dose'] as num).toDouble(),
              doseMode: med['dose_mode'] as String? ?? 'manual',
              notes: med['notes'],
            ).toMap()..remove('id');
            final newMedId = await txn.insert('medicines', map);
            medicineIdMap[oldMedId] = newMedId;
            medicineCount++;
          }
        }
      }

      if (doseData.isNotEmpty) {
        for (final entry in doseData.entries) {
          final newMedId = medicineIdMap[int.parse(entry.key)];
          if (newMedId == null) continue;
          for (final e in _asMapList(entry.value)) {
            final map = MedicineDoseEntry(
              medicineId: newMedId,
              takenAt: DateTime.parse(e['taken_at']),
              source: e['source'] as String,
              amount: (e['amount'] as num).toDouble(),
            ).toMap()..remove('id');
            await txn.insert('medicine_dose_entries', map);
            doseCount++;
          }
        }
      }

      if (medicalData.isNotEmpty) {
        for (final entry in medicalData.entries) {
          final newMemberId = memberIdMap[int.parse(entry.key)];
          if (newMemberId == null) continue;
          for (final r in _asMapList(entry.value)) {
            final map = MedicalReport(
              memberId: newMemberId,
              title: r['title'],
              type: r['type'],
              reportDate: DateTime.parse(r['report_date']),
              filePaths: r['file_paths'] != null && r['file_paths'] != ''
                  ? (r['file_paths'] as String).split('|') : [],
              notes: r['notes'],
            ).toMap()..remove('id');
            await txn.insert('medical_reports', map);
            medicalCount++;
          }
        }
      }

      for (final d in diariesData) {
        final map = DiaryEntry(
          title: d['title'], content: d['content'],
          entryDate: DateTime.parse(d['entry_date']), mood: d['mood'],
          photoPaths: d['photo_paths'] != null && d['photo_paths'] != ''
              ? (d['photo_paths'] as String).split('|') : [],
        ).toMap()..remove('id');
        await txn.insert('diary_entries', map);
        diaryCount++;
      }

      for (final p in passwordsData) {
        final map = PasswordEntry(
          category: p['category'], title: p['title'], username: p['username'],
          encryptedPassword: p['encrypted_password'], notes: p['notes'],
          updatedAt: DateTime.parse(p['updated_at']),
        ).toMap()..remove('id');
        await txn.insert('password_entries', map);
        passwordCount++;
      }

      return {
        'members': memberCount, 'health': healthCount,
        'diaries': diaryCount, 'passwords': passwordCount,
        'medical': medicalCount, 'medicines': medicineCount,
        'doseEntries': doseCount,
      };
    });
  }

  String _encryptWithPassword(String plainText, String password) {
    final keyBytes  = sha256.convert(utf8.encode('${password}_fambak_salt')).bytes;
    final key       = enc.Key(Uint8List.fromList(keyBytes));
    final iv        = enc.IV.fromSecureRandom(16);
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encrypt(plainText, iv: iv);
    return '${base64Encode(iv.bytes)}.${encrypted.base64}';
  }

  String _decryptWithPassword(String combined, String password) {
    final parts = combined.split('.');
    if (parts.length != 2) throw const FormatException('备份文件格式错误');
    final iv        = enc.IV(base64Decode(parts[0]));
    final keyBytes  = sha256.convert(utf8.encode('${password}_fambak_salt')).bytes;
    final key       = enc.Key(Uint8List.fromList(keyBytes));
    final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));
    return encrypter.decrypt64(parts[1], iv: iv);
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.parse(value);
    throw FormatException('无效的整数: $value');
  }

  static List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return [];
    return value.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// 兼容 map（按成员/药物 id 分组）与 list（含 member_id 字段）两种备份格式
  static Map<String, dynamic> _normalizeKeyedRecords(
    dynamic raw,
    List<Map<String, dynamic>> membersData, {
    String memberIdField = 'member_id',
  }) {
    if (raw == null) return {};
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    if (raw is List) {
      final grouped = <String, List<Map<String, dynamic>>>{};
      for (final item in _asMapList(raw)) {
        final id = item[memberIdField] ?? item['medicine_id'];
        if (id == null) continue;
        final key = _asInt(id).toString();
        grouped.putIfAbsent(key, () => []).add(item);
      }
      return grouped;
    }
    return {};
  }
}
