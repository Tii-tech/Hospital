import '../models/patient_model.dart';
import '../models/bed_model.dart';
import '../models/reminder_model.dart';
import '../models/bill_model.dart';
import 'db_helper.dart';

class AppState {
  static final AppState instance = AppState._internal();
  factory AppState() => instance;
  AppState._internal();

  final List<Patient> patients = [];
  final List<HospitalBed> beds = [];
  final List<MedicineReminder> reminders = [];
  final List<PatientBill> bills = [];

  Future<void> initializeData() async {
    final loadedPatients = await DatabaseHelper.instance.getPatients();
    final loadedBeds = await DatabaseHelper.instance.getBeds();
    final loadedReminders = await DatabaseHelper.instance.getReminders();
    final loadedBills = await DatabaseHelper.instance.getBills();

    patients.clear();
    beds.clear();
    reminders.clear();
    bills.clear();

    patients.addAll(loadedPatients);
    beds.addAll(loadedBeds);
    reminders.addAll(loadedReminders);
    bills.addAll(loadedBills);
  }

  Future<void> persistPatient(Patient patient) async {
    final index = patients.indexWhere((p) => p.id == patient.id);
    if (index >= 0) {
      patients[index] = patient;
    } else {
      patients.add(patient);
    }
    await DatabaseHelper.instance.savePatient(patient);
  }

  Future<void> persistBed(HospitalBed bed) async {
    final index = beds.indexWhere((b) => b.bedId == bed.bedId);
    if (index >= 0) {
      beds[index] = bed;
    } else {
      beds.add(bed);
    }
    await DatabaseHelper.instance.saveBed(bed);
  }

  Future<void> removeBed(HospitalBed bed) async {
    beds.removeWhere((b) => b.bedId == bed.bedId);
    await DatabaseHelper.instance.deleteBed(bed.bedId);
  }

  Future<void> persistReminder(MedicineReminder rem) async {
    final index = reminders.indexWhere((r) => r.id == rem.id);
    if (index >= 0) {
      reminders[index] = rem;
    } else {
      reminders.add(rem);
    }
    await DatabaseHelper.instance.saveReminder(rem);
  }

  Future<void> removeReminder(MedicineReminder rem) async {
    reminders.removeWhere((r) => r.id == rem.id);
    await DatabaseHelper.instance.deleteReminder(rem.id);
  }

  Future<void> persistBill(PatientBill bill) async {
    final index = bills.indexWhere((b) => b.id == bill.id);
    if (index >= 0) {
      bills[index] = bill;
    } else {
      bills.add(bill);
    }
    await DatabaseHelper.instance.saveBill(bill);
  }

  Future<void> removeBill(PatientBill bill) async {
    bills.removeWhere((b) => b.id == bill.id);
    await DatabaseHelper.instance.deleteBill(bill.id);
  }
}