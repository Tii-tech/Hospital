class PatientVisit {
  final DateTime date;
  final String complaint;
  final String diagnosis;
  final List<String> medicines;
  final List<String> reports;

  PatientVisit({
    required this.date,
    required this.complaint,
    required this.diagnosis,
    required this.medicines,
    required this.reports,
  });
}

class TreatmentItem {
  final String id;
  final String title;
  final String type;
  final String scheduledTime;
  bool isCompleted;
  DateTime? givenAt;

  TreatmentItem({
    required this.id,
    required this.title,
    required this.type,
    required this.scheduledTime,
    this.isCompleted = false,
    this.givenAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'type': type,
      'scheduledTime': scheduledTime,
      'isCompleted': isCompleted ? 1 : 0,
      'givenAt': givenAt?.toIso8601String(),
    };
  }

  factory TreatmentItem.fromMap(Map<String, dynamic> map) {
    return TreatmentItem(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      type: map['type'] ?? 'Medicine',
      scheduledTime: map['scheduledTime'] ?? '',
      isCompleted: (map['isCompleted'] ?? 0) == 1,
      givenAt: map['givenAt'] != null ? DateTime.tryParse(map['givenAt']) : null,
    );
  }
}

class AdmissionHistory {
  final DateTime admittedOn;
  DateTime? dischargedOn;
  final String reason;
  final String roomBedNumber;
  final List<TreatmentItem> treatments;

  AdmissionHistory({
    required this.admittedOn,
    this.dischargedOn,
    required this.reason,
    required this.roomBedNumber,
    List<TreatmentItem>? treatments,
  }) : treatments = treatments ?? [];
}

class LabReport {
  final String id;
  final String title;
  final String filePath;
  final DateTime uploadedAt;

  LabReport({
    required this.id,
    required this.title,
    required this.filePath,
    required this.uploadedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'filePath': filePath,
      'uploadedAt': uploadedAt.toIso8601String(),
    };
  }

  factory LabReport.fromMap(Map<String, dynamic> map) {
    return LabReport(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      filePath: map['filePath'] ?? '',
      uploadedAt: map['uploadedAt'] != null
          ? DateTime.tryParse(map['uploadedAt']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}

class Patient {
  final String id;
  final String name;
  final int age;
  final String gender;
  final String phone;
  final List<PatientVisit> visits;
  final List<AdmissionHistory> admissions;
  final List<LabReport> labReports;

  Patient({
    required this.id,
    required this.name,
    required this.age,
    required this.gender,
    required this.phone,
    List<PatientVisit>? visits,
    List<AdmissionHistory>? admissions,
    List<LabReport>? labReports,
  })  : visits = visits ?? [],
        admissions = admissions ?? [],
        labReports = labReports ?? [];
}