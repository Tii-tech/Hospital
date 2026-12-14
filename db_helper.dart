import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/patient_model.dart';
import '../models/bed_model.dart';
import '../models/reminder_model.dart';
import '../models/bill_model.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Database? _database;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbDirectory = await getApplicationDocumentsDirectory();
    final dbPath = join(dbDirectory.path, 'hospital_data.db');

    return await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: _onCreate,
      ),
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE patients (
        id TEXT PRIMARY KEY,
        name TEXT,
        age INTEGER,
        gender TEXT,
        phone TEXT,
        visits TEXT,
        admissions TEXT,
        labReports TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE beds (
        bedId TEXT PRIMARY KEY,
        roomName TEXT,
        occupiedPatientId TEXT,
        admittedAt TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE reminders (
        id TEXT PRIMARY KEY,
        patientId TEXT,
        medicineName TEXT,
        dueTime TEXT,
        isTriggered INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE bills (
        id TEXT PRIMARY KEY,
        patientId TEXT,
        diagnosisReason TEXT,
        date TEXT,
        items TEXT,
        discount REAL,
        paymentStatus TEXT,
        paymentMode TEXT
      )
    ''');
  }

  // PATIENT OPERATIONS
  Future<List<Patient>> getPatients() async {
    final db = await database;
    final res = await db.query('patients');

    return res.map((map) {
      final visitsRaw = jsonDecode(map['visits'] as String? ?? '[]') as List;
      final admissionsRaw = jsonDecode(map['admissions'] as String? ?? '[]') as List;
      final reportsRaw = jsonDecode(map['labReports'] as String? ?? '[]') as List;

      return Patient(
        id: map['id'] as String,
        name: map['name'] as String,
        age: map['age'] as int,
        gender: map['gender'] as String,
        phone: map['phone'] as String,
        visits: visitsRaw.map((v) => PatientVisit(
          date: DateTime.parse(v['date']),
          complaint: v['complaint'],
          diagnosis: v['diagnosis'],
          medicines: List<String>.from(v['medicines'] ?? []),
          reports: List<String>.from(v['reports'] ?? []),
        )).toList(),
        admissions: admissionsRaw.map((a) {
          final treatRaw = (a['treatments'] as List? ?? []);
          return AdmissionHistory(
            admittedOn: DateTime.parse(a['admittedOn']),
            dischargedOn: a['dischargedOn'] != null ? DateTime.parse(a['dischargedOn']) : null,
            reason: a['reason'],
            roomBedNumber: a['roomBedNumber'],
            treatments: treatRaw.map((t) => TreatmentItem.fromMap(t)).toList(),
          );
        }).toList(),
        labReports: reportsRaw.map<LabReport>((r) {
          if (r is Map) {
            return LabReport.fromMap(Map<String, dynamic>.from(r));
          } else {
            return LabReport(
              id: 'REP_${DateTime.now().millisecondsSinceEpoch}',
              title: r.toString(),
              filePath: '',
              uploadedAt: DateTime.now(),
            );
          }
        }).toList(),
      );
    }).toList();
  }

  Future<void> savePatient(Patient patient) async {
    final db = await database;
    final visitsJson = jsonEncode(patient.visits.map((v) => {
      'date': v.date.toIso8601String(),
      'complaint': v.complaint,
      'diagnosis': v.diagnosis,
      'medicines': v.medicines,
      'reports': v.reports,
    }).toList());

    final admissionsJson = jsonEncode(patient.admissions.map((a) => {
      'admittedOn': a.admittedOn.toIso8601String(),
      'dischargedOn': a.dischargedOn?.toIso8601String(),
      'reason': a.reason,
      'roomBedNumber': a.roomBedNumber,
      'treatments': a.treatments.map((t) => t.toMap()).toList(),
    }).toList());

    final reportsJson = jsonEncode(patient.labReports.map((r) => r.toMap()).toList());

    await db.insert(
      'patients',
      {
        'id': patient.id,
        'name': patient.name,
        'age': patient.age,
        'gender': patient.gender,
        'phone': patient.phone,
        'visits': visitsJson,
        'admissions': admissionsJson,
        'labReports': reportsJson,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // BED OPERATIONS
  Future<List<HospitalBed>> getBeds() async {
    final db = await database;
    final res = await db.query('beds');
    return res.map((m) => HospitalBed(
      bedId: m['bedId'] as String,
      roomName: m['roomName'] as String,
      occupiedPatientId: m['occupiedPatientId'] as String?,
      admittedAt: m['admittedAt'] != null ? DateTime.parse(m['admittedAt'] as String) : null,
    )).toList();
  }

  Future<void> saveBed(HospitalBed bed) async {
    final db = await database;
    await db.insert(
      'beds',
      {
        'bedId': bed.bedId,
        'roomName': bed.roomName,
        'occupiedPatientId': bed.occupiedPatientId,
        'admittedAt': bed.admittedAt?.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBed(String bedId) async {
    final db = await database;
    await db.delete('beds', where: 'bedId = ?', whereArgs: [bedId]);
  }

  // REMINDER OPERATIONS
  Future<List<MedicineReminder>> getReminders() async {
    final db = await database;
    final res = await db.query('reminders');
    return res.map((m) => MedicineReminder(
      id: m['id'] as String,
      patientId: m['patientId'] as String,
      medicineName: m['medicineName'] as String,
      dueTime: DateTime.parse(m['dueTime'] as String),
      isTriggered: (m['isTriggered'] as int) == 1,
    )).toList();
  }

  Future<void> saveReminder(MedicineReminder rem) async {
    final db = await database;
    await db.insert(
      'reminders',
      {
        'id': rem.id,
        'patientId': rem.patientId,
        'medicineName': rem.medicineName,
        'dueTime': rem.dueTime.toIso8601String(),
        'isTriggered': rem.isTriggered ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteReminder(String id) async {
    final db = await database;
    await db.delete('reminders', where: 'id = ?', whereArgs: [id]);
  }

  // BILL OPERATIONS
  Future<List<PatientBill>> getBills() async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bills (
        id TEXT PRIMARY KEY,
        patientId TEXT,
        diagnosisReason TEXT,
        date TEXT,
        items TEXT,
        discount REAL,
        paymentStatus TEXT,
        paymentMode TEXT
      )
    ''');

    final res = await db.query('bills');
    return res.map((m) {
      final itemsRaw = jsonDecode(m['items'] as String? ?? '[]') as List;
      return PatientBill(
        id: m['id'] as String,
        patientId: m['patientId'] as String,
        diagnosisReason: m['diagnosisReason'] as String? ?? 'General Medical Treatment',
        date: DateTime.parse(m['date'] as String),
        items: itemsRaw.map((it) => BillItem.fromMap(it)).toList(),
        discount: (m['discount'] as num?)?.toDouble() ?? 0.0,
        paymentStatus: m['paymentStatus'] as String? ?? 'Paid',
        paymentMode: m['paymentMode'] as String? ?? 'Cash',
      );
    }).toList();
  }

  Future<void> saveBill(PatientBill bill) async {
    final db = await database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bills (
        id TEXT PRIMARY KEY,
        patientId TEXT,
        diagnosisReason TEXT,
        date TEXT,
        items TEXT,
        discount REAL,
        paymentStatus TEXT,
        paymentMode TEXT
      )
    ''');

    final itemsJson = jsonEncode(bill.items.map((i) => i.toMap()).toList());

    await db.insert(
      'bills',
      {
        'id': bill.id,
        'patientId': bill.patientId,
        'diagnosisReason': bill.diagnosisReason,
        'date': bill.date.toIso8601String(),
        'items': itemsJson,
        'discount': bill.discount,
        'paymentStatus': bill.paymentStatus,
        'paymentMode': bill.paymentMode,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBill(String id) async {
    final db = await database;
    await db.delete('bills', where: 'id = ?', whereArgs: [id]);
  }
}