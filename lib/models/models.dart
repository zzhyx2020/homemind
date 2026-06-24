// lib/models/models.dart

// ──────────────────────────────────────────
// 家庭成员
// ──────────────────────────────────────────
class Member {
  final int? id;
  final String name;
  final String relation;
  final DateTime birthday;
  final String? avatarPath;
  final String? notes;

  Member({this.id, required this.name, required this.relation,
      required this.birthday, this.avatarPath, this.notes});

  int get age {
    final now = DateTime.now();
    int age = now.year - birthday.year;
    if (now.month < birthday.month ||
        (now.month == birthday.month && now.day < birthday.day)) age--;
    return age;
  }

  Map<String, dynamic> toMap() => {
    'id': id, 'name': name, 'relation': relation,
    'birthday': birthday.toIso8601String(),
    'avatar_path': avatarPath, 'notes': notes,
  };

  factory Member.fromMap(Map<String, dynamic> m) => Member(
    id: m['id'], name: m['name'], relation: m['relation'],
    birthday: DateTime.parse(m['birthday']),
    avatarPath: m['avatar_path'], notes: m['notes'],
  );

  Member copyWith({int? id, String? name, String? relation,
      DateTime? birthday, String? avatarPath, String? notes}) =>
      Member(id: id ?? this.id, name: name ?? this.name,
          relation: relation ?? this.relation,
          birthday: birthday ?? this.birthday,
          avatarPath: avatarPath ?? this.avatarPath,
          notes: notes ?? this.notes);
}

// ──────────────────────────────────────────
// 健康记录（身高/体重/血糖/血压）
// ──────────────────────────────────────────
class HealthRecord {
  final int? id;
  final int memberId;
  final double? height;
  final double? weight;
  final double? bloodSugar;      // 血糖 mmol/L
  final int? bloodPressureHigh;  // 收缩压
  final int? bloodPressureLow;   // 舒张压
  final String? diet;            // 饮食记录
  final DateTime recordDate;
  final String? notes;

  HealthRecord({this.id, required this.memberId, this.height, this.weight,
      this.bloodSugar, this.bloodPressureHigh, this.bloodPressureLow,
      this.diet, required this.recordDate, this.notes});

  double? get bmi {
    if (height == null || weight == null || height! <= 0) return null;
    final h = height! / 100;
    return weight! / (h * h);
  }

  String get bmiLabel {
    final b = bmi;
    if (b == null) return '-';
    if (b < 18.5) return '偏瘦';
    if (b < 24.0) return '正常';
    if (b < 28.0) return '偏重';
    return '肥胖';
  }

  Map<String, dynamic> toMap() => {
    'id': id, 'member_id': memberId,
    'height': height, 'weight': weight,
    'blood_sugar': bloodSugar,
    'blood_pressure_high': bloodPressureHigh,
    'blood_pressure_low': bloodPressureLow,
    'diet': diet,
    'record_date': recordDate.toIso8601String(), 'notes': notes,
  };

  factory HealthRecord.fromMap(Map<String, dynamic> m) => HealthRecord(
    id: m['id'], memberId: m['member_id'],
    height: m['height']?.toDouble(), weight: m['weight']?.toDouble(),
    bloodSugar: m['blood_sugar']?.toDouble(),
    bloodPressureHigh: m['blood_pressure_high'],
    bloodPressureLow: m['blood_pressure_low'],
    diet: m['diet'],
    recordDate: DateTime.parse(m['record_date']), notes: m['notes'],
  );
}

// ──────────────────────────────────────────
// 体检报告 / 病历 / 检查结果
// ──────────────────────────────────────────
class MedicalReport {
  final int? id;
  final int memberId;
  final String title;
  final String type;       // 体检报告 / 病历 / 检查结果 / 处方
  final DateTime reportDate;
  final List<String> filePaths;  // 图片或PDF路径
  final String? notes;

  MedicalReport({this.id, required this.memberId, required this.title,
      required this.type, required this.reportDate,
      this.filePaths = const [], this.notes});

  Map<String, dynamic> toMap() => {
    'id': id, 'member_id': memberId, 'title': title, 'type': type,
    'report_date': reportDate.toIso8601String(),
    'file_paths': filePaths.join('|'), 'notes': notes,
  };

  factory MedicalReport.fromMap(Map<String, dynamic> m) => MedicalReport(
    id: m['id'], memberId: m['member_id'],
    title: m['title'], type: m['type'],
    reportDate: DateTime.parse(m['report_date']),
    filePaths: m['file_paths'] != null && m['file_paths'] != ''
        ? (m['file_paths'] as String).split('|') : [],
    notes: m['notes'],
  );
}

// ──────────────────────────────────────────
// 药物管理
// ──────────────────────────────────────────
class Medicine {
  final int? id;
  final int memberId;
  final String name;
  final double initialAmount;   // 初始用量（粒/片/mg等）
  final String unit;            // 单位：粒、片、mg、ml
  final DateTime startDate;
  final int timesPerDay;        // 每日计划服药次数
  final double amountPerDose;   // 每次用量
  final String doseMode;        // manual | auto
  final String? notes;

  Medicine({this.id, required this.memberId, required this.name,
      required this.initialAmount, required this.unit,
      required this.startDate, required this.timesPerDay,
      required this.amountPerDose, this.doseMode = 'manual', this.notes});

  Map<String, dynamic> toMap() => {
    'id': id, 'member_id': memberId, 'name': name,
    'initial_amount': initialAmount, 'unit': unit,
    'start_date': startDate.toIso8601String(),
    'times_per_day': timesPerDay,
    'amount_per_dose': amountPerDose,
    'dose_mode': doseMode,
    'notes': notes,
  };

  factory Medicine.fromMap(Map<String, dynamic> m) => Medicine(
    id: m['id'], memberId: m['member_id'], name: m['name'],
    initialAmount: m['initial_amount'].toDouble(), unit: m['unit'],
    startDate: DateTime.parse(m['start_date']),
    timesPerDay: m['times_per_day'],
    amountPerDose: m['amount_per_dose'].toDouble(),
    doseMode: m['dose_mode'] as String? ?? 'manual',
    notes: m['notes'],
  );

  Medicine copyWith({int? id, int? memberId, String? name,
      double? initialAmount, String? unit, DateTime? startDate,
      int? timesPerDay, double? amountPerDose, String? doseMode, String? notes}) =>
      Medicine(
        id: id ?? this.id, memberId: memberId ?? this.memberId,
        name: name ?? this.name, initialAmount: initialAmount ?? this.initialAmount,
        unit: unit ?? this.unit, startDate: startDate ?? this.startDate,
        timesPerDay: timesPerDay ?? this.timesPerDay,
        amountPerDose: amountPerDose ?? this.amountPerDose,
        doseMode: doseMode ?? this.doseMode, notes: notes ?? this.notes,
      );
}

// ──────────────────────────────────────────
// 单次服药记录（手动 / 自动）
// ──────────────────────────────────────────
class MedicineDoseEntry {
  final int? id;
  final int medicineId;
  final DateTime takenAt;
  final String source;   // manual | auto
  final double amount;

  MedicineDoseEntry({this.id, required this.medicineId, required this.takenAt,
      required this.source, required this.amount});

  Map<String, dynamic> toMap() => {
    'id': id, 'medicine_id': medicineId,
    'taken_at': takenAt.toIso8601String(),
    'source': source, 'amount': amount,
  };

  factory MedicineDoseEntry.fromMap(Map<String, dynamic> m) => MedicineDoseEntry(
    id: m['id'], medicineId: m['medicine_id'],
    takenAt: DateTime.parse(m['taken_at']),
    source: m['source'] as String,
    amount: (m['amount'] as num).toDouble(),
  );
}

// ──────────────────────────────────────────
// 每日服药汇总（兼容旧数据，逐步弃用）
// ──────────────────────────────────────────
class MedicineDoseLog {
  final int? id;
  final int medicineId;
  final DateTime logDate;
  final int actualTimes;     // 当日实际服药次数
  final double actualAmount; // 当日实际用量

  MedicineDoseLog({this.id, required this.medicineId,
      required this.logDate, required this.actualTimes,
      required this.actualAmount});

  Map<String, dynamic> toMap() => {
    'id': id, 'medicine_id': medicineId,
    'log_date': logDate.toIso8601String(),
    'actual_times': actualTimes, 'actual_amount': actualAmount,
  };

  factory MedicineDoseLog.fromMap(Map<String, dynamic> m) => MedicineDoseLog(
    id: m['id'], medicineId: m['medicine_id'],
    logDate: DateTime.parse(m['log_date']),
    actualTimes: m['actual_times'],
    actualAmount: m['actual_amount'].toDouble(),
  );
}

// ──────────────────────────────────────────
// 家庭日记
// ──────────────────────────────────────────
class DiaryEntry {
  final int? id;
  final String title;
  final String content;
  final DateTime entryDate;
  final String? mood;
  final List<String> photoPaths;

  DiaryEntry({this.id, required this.title, required this.content,
      required this.entryDate, this.mood, this.photoPaths = const []});

  Map<String, dynamic> toMap() => {
    'id': id, 'title': title, 'content': content,
    'entry_date': entryDate.toIso8601String(), 'mood': mood,
    'photo_paths': photoPaths.join('|'),
  };

  factory DiaryEntry.fromMap(Map<String, dynamic> m) => DiaryEntry(
    id: m['id'], title: m['title'], content: m['content'],
    entryDate: DateTime.parse(m['entry_date']), mood: m['mood'],
    photoPaths: m['photo_paths'] != null && m['photo_paths'] != ''
        ? (m['photo_paths'] as String).split('|') : [],
  );
}

// ──────────────────────────────────────────
// 密码条目
// ──────────────────────────────────────────
class PasswordEntry {
  final int? id;
  final String category;
  final String title;
  final String username;
  final String encryptedPassword;
  final String? notes;
  final DateTime updatedAt;

  PasswordEntry({this.id, required this.category, required this.title,
      required this.username, required this.encryptedPassword,
      this.notes, required this.updatedAt});

  Map<String, dynamic> toMap() => {
    'id': id, 'category': category, 'title': title, 'username': username,
    'encrypted_password': encryptedPassword, 'notes': notes,
    'updated_at': updatedAt.toIso8601String(),
  };

  factory PasswordEntry.fromMap(Map<String, dynamic> m) => PasswordEntry(
    id: m['id'], category: m['category'], title: m['title'],
    username: m['username'], encryptedPassword: m['encrypted_password'],
    notes: m['notes'], updatedAt: DateTime.parse(m['updated_at']),
  );

  PasswordEntry copyWith({int? id, String? category, String? title,
      String? username, String? encryptedPassword,
      String? notes, DateTime? updatedAt}) =>
      PasswordEntry(id: id ?? this.id, category: category ?? this.category,
          title: title ?? this.title, username: username ?? this.username,
          encryptedPassword: encryptedPassword ?? this.encryptedPassword,
          notes: notes ?? this.notes, updatedAt: updatedAt ?? this.updatedAt);
}
