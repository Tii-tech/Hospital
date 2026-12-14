import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../models/patient_model.dart';
import '../models/reminder_model.dart';

class ReminderAlertScreen extends StatefulWidget {
  final VoidCallback onStateChanged;

  const ReminderAlertScreen({super.key, required this.onStateChanged});

  @override
  State<ReminderAlertScreen> createState() => _ReminderAlertScreenState();
}

class _ReminderAlertScreenState extends State<ReminderAlertScreen> {
  String? _selectedPatientId;
  final _medNameCtrl = TextEditingController();
  int _minutesAfter = 30;

  void _addReminder() async {
    if (_selectedPatientId == null || _medNameCtrl.text.trim().isEmpty) return;

    final due = DateTime.now().add(Duration(minutes: _minutesAfter));
    final reminder = MedicineReminder(
      id: 'R_${DateTime.now().millisecondsSinceEpoch}',
      patientId: _selectedPatientId!,
      medicineName: _medNameCtrl.text.trim(),
      dueTime: due,
    );

    // Save reminder to offline SQLite
    await AppState.instance.persistReminder(reminder);

    setState(() {
      _medNameCtrl.clear();
    });

    widget.onStateChanged();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Medication reminder scheduled for $_minutesAfter minutes later.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final patients = AppState.instance.patients;
    final reminders = AppState.instance.reminders;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Column: Add Schedule Form
        Expanded(
          flex: 4,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Schedule Medication Reminder',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                      labelText: 'Select Inpatient / Patient',
                      border: OutlineInputBorder(),
                    ),
                    value: _selectedPatientId,
                    items: patients
                        .map((p) => DropdownMenuItem(
                      value: p.id,
                      child: Text('${p.name} (${p.id})'),
                    ))
                        .toList(),
                    onChanged: (id) => setState(() => _selectedPatientId = id),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _medNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Medication Name / Infusion',
                      hintText: 'e.g., Inj. Ceftriaxone 1g / Paracetamol IV',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    decoration: const InputDecoration(
                      labelText: 'Administration Interval',
                      border: OutlineInputBorder(),
                    ),
                    value: _minutesAfter,
                    items: const [
                      DropdownMenuItem(value: 1, child: Text('After 1 Minute (Quick Test)')),
                      DropdownMenuItem(value: 15, child: Text('After 15 Minutes')),
                      DropdownMenuItem(value: 30, child: Text('After 30 Minutes (Standard)')),
                      DropdownMenuItem(value: 60, child: Text('After 1 Hour')),
                    ],
                    onChanged: (v) => setState(() => _minutesAfter = v ?? 30),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: _addReminder,
                      icon: const Icon(Icons.alarm_add),
                      label: const Text('Set Medication Reminder'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        // Right Column: Active Reminders Schedule
        Expanded(
          flex: 6,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Active Reminders & Administration Schedule:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: reminders.isEmpty
                        ? const Center(
                      child: Text(
                        'No active medication doses scheduled.',
                        style: TextStyle(color: Colors.black45),
                      ),
                    )
                        : ListView.separated(
                      itemCount: reminders.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (context, idx) {
                        final rem = reminders.reversed.toList()[idx];
                        Patient? p;
                        try {
                          p = patients.firstWhere((pt) => pt.id == rem.patientId);
                        } catch (_) {}

                        return ListTile(
                          leading: Icon(
                            rem.isTriggered ? Icons.alarm_on : Icons.alarm,
                            color: rem.isTriggered ? Colors.red : Colors.teal,
                            size: 28,
                          ),
                          title: Text(
                            'Rx: ${rem.medicineName} -> Patient: ${p?.name ?? rem.patientId}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            'Scheduled Time: ${rem.dueTime.toString().substring(11, 19)} | Status: ${rem.isTriggered ? "Due / Triggered" : "Scheduled (Pending)"}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                            tooltip: 'Dismiss & Remove Alert',
                            onPressed: () async {
                              await AppState.instance.removeReminder(rem);
                              setState(() {});
                              widget.onStateChanged();
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}