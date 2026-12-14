class HospitalBed {
  final String bedId;
  final String roomName;
  String? occupiedPatientId;
  DateTime? admittedAt;

  HospitalBed({
    required this.bedId,
    required this.roomName,
    this.occupiedPatientId,
    this.admittedAt,
  });
}