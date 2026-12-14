import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data/app_state.dart';
import 'models/patient_model.dart';
import 'models/reminder_model.dart';
import 'screens/dashboard_screen.dart';
import 'screens/room_bed_screen.dart';
import 'screens/patient_management_screen.dart';
import 'screens/doctor_desk_screen.dart';
import 'screens/billing_screen.dart';
import 'screens/report_upload_screen.dart';
import 'screens/reminder_alert_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.instance.initializeData();
  runApp(const HospitalApp());
}

class HospitalApp extends StatelessWidget {
  const HospitalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hospital Management System',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: const Color(0xFF0F766E),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          primary: const Color(0xFF0F766E),
          secondary: const Color(0xFF0284C7),
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        fontFamily: 'Segoe UI',
        useMaterial3: true,
      ),
      home: const MainShellScreen(),
    );
  }
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedTabIndex = 0; // Default: Dashboard

  Timer? _scheduleCheckerTimer;
  Timer? _blinkerTimer;
  bool _isBlinkingRed = false;
  bool _alarmActive = false;
  String _alarmMessage = '';

  @override
  void initState() {
    super.initState();
    _startReminderEngine();
  }

  void _startReminderEngine() {
    _scheduleCheckerTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      final now = DateTime.now();
      for (var reminder in AppState.instance.reminders) {
        if (!reminder.isTriggered && now.isAfter(reminder.dueTime)) {
          reminder.isTriggered = true;
          await AppState.instance.persistReminder(reminder);
          _triggerAlarm(reminder);
          break;
        }
      }
    });
  }

  void _triggerAlarm(MedicineReminder reminder) {
    Patient? patient;
    try {
      patient = AppState.instance.patients.firstWhere((p) => p.id == reminder.patientId);
    } catch (_) {}

    setState(() {
      _alarmActive = true;
      _alarmMessage = 'MEDICATION DUE: Time to administer "${reminder.medicineName}" to patient ${patient?.name ?? reminder.patientId}!';
    });

    SystemSound.play(SystemSoundType.alert);

    try {
      if (Platform.isWindows) {
        Process.run('powershell', ['-c', '[console]::beep(1000, 500)']);
      } else if (Platform.isMacOS) {
        Process.run('afplay', ['/System/Library/Sounds/Ping.aiff']);
      }
    } catch (e) {
      // ignore: avoid_print
      print('Sound alert error: $e');
    }

    _blinkerTimer?.cancel();
    _blinkerTimer = Timer.periodic(const Duration(milliseconds: 500), (t) {
      if (!_alarmActive) {
        t.cancel();
      } else {
        setState(() {
          _isBlinkingRed = !_isBlinkingRed;
        });
      }
    });
  }

  void _dismissAlarm() {
    setState(() {
      _alarmActive = false;
      _isBlinkingRed = false;
    });
    _blinkerTimer?.cancel();
  }

  @override
  void dispose() {
    _scheduleCheckerTimer?.cancel();
    _blinkerTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          if (_alarmActive)
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
              color: _isBlinkingRed ? Colors.red.shade700 : Colors.red.shade900,
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _alarmMessage,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.white),
                    icon: const Icon(Icons.check, color: Colors.red),
                    label: const Text('Acknowledge / Dismiss', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                    onPressed: _dismissAlarm,
                  )
                ],
              ),
            ),
          Expanded(
            child: Row(
              children: [
                // Left Desktop Sidebar
                NavigationRail(
                  selectedIndex: _selectedTabIndex,
                  backgroundColor: Colors.white,
                  elevation: 2,
                  extended: true,
                  minExtendedWidth: 230,
                  leading: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Theme.of(context).primaryColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.local_hospital, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'HOSPITAL OS',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ],
                    ),
                  ),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard),
                      label: Text('Dashboard'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.bed_outlined),
                      selectedIcon: Icon(Icons.bed),
                      label: Text('Wards & Beds'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.people_outline),
                      selectedIcon: Icon(Icons.people),
                      label: Text('Patient Directory'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.medical_services_outlined),
                      selectedIcon: Icon(Icons.medical_services),
                      label: Text('OPD Consultation'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.receipt_long_outlined),
                      selectedIcon: Icon(Icons.receipt_long),
                      label: Text('Billing & Invoices'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.upload_file_outlined),
                      selectedIcon: Icon(Icons.upload_file),
                      label: Text('Diagnostic Reports'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.alarm_outlined),
                      selectedIcon: Icon(Icons.alarm),
                      label: Text('Dose Reminders'),
                    ),
                  ],
                  onDestinationSelected: (idx) {
                    setState(() => _selectedTabIndex = idx);
                  },
                ),
                const VerticalDivider(thickness: 1, width: 1, color: Color(0xFFE2E8F0)),
                // Right Screen Render
                Expanded(
                  child: Container(
                    color: const Color(0xFFF8FAFC),
                    padding: const EdgeInsets.all(24.0),
                    child: _buildBody(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    switch (_selectedTabIndex) {
      case 0:
        return DashboardScreen(
          onNavigate: (index) {
            setState(() => _selectedTabIndex = index);
          },
        );
      case 1:
        return RoomBedScreen(onStateChanged: () => setState(() {}));
      case 2:
        return PatientManagementScreen(onStateChanged: () => setState(() {}));
      case 3:
        return DoctorDeskScreen(onStateChanged: () => setState(() {}));
      case 4:
        return BillingScreen(onStateChanged: () => setState(() {}));
      case 5:
        return ReportUploadScreen(onStateChanged: () => setState(() {}));
      case 6:
        return ReminderAlertScreen(onStateChanged: () => setState(() {}));
      default:
        return const Center(child: Text('Not Found'));
    }
  }
}