class MedicineReminder {
  final String id;
  final String patientId;
  final String medicineName;
  final DateTime dueTime;
  bool isTriggered;

  MedicineReminder({
    required this.id,
    required this.patientId,
    required this.medicineName,
    required this.dueTime,
    this.isTriggered = false,
  });
}