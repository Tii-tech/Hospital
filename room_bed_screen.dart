import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../models/bed_model.dart';
import '../models/patient_model.dart';

class RoomBedScreen extends StatefulWidget {
  final VoidCallback onStateChanged;

  const RoomBedScreen({super.key, required this.onStateChanged});

  @override
  State<RoomBedScreen> createState() => _RoomBedScreenState();
}

class _RoomBedScreenState extends State<RoomBedScreen> {
  final _roomNameCtrl = TextEditingController();
  final _bedIdCtrl = TextEditingController();

  void _showAddBedDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add New Bed / Ward'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _roomNameCtrl,
              decoration: const InputDecoration(labelText: 'Ward / Unit Name (e.g., ICU, General Ward, Deluxe)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bedIdCtrl,
              decoration: const InputDecoration(labelText: 'Bed Identifier / Number (e.g., Bed-101, ICU-04)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (_roomNameCtrl.text.isNotEmpty && _bedIdCtrl.text.isNotEmpty) {
                final newBed = HospitalBed(
                  bedId: _bedIdCtrl.text.trim(),
                  roomName: _roomNameCtrl.text.trim(),
                );

                await AppState.instance.persistBed(newBed);
                setState(() {});
                _roomNameCtrl.clear();
                _bedIdCtrl.clear();
                widget.onStateChanged();
                if (mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Save Bed'),
          ),
        ],
      ),
    );
  }

  void _showCreatePatientDialog(Function(String) onPatientCreated) {
    final idCtrl = TextEditingController(text: 'P${1000 + AppState.instance.patients.length + 1}');
    final nameCtrl = TextEditingController();
    final ageCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String gender = 'Male';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          title: const Text('Quick Patient Registration'),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Patient ID / UHID')),
                  const SizedBox(height: 10),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                  const SizedBox(height: 10),
                  TextField(controller: ageCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Age (Years)')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: gender,
                    decoration: const InputDecoration(labelText: 'Gender'),
                    items: ['Male', 'Female', 'Other'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                    onChanged: (v) => setDlgState(() => gender = v ?? 'Male'),
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contact Number')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isNotEmpty) {
                  final newP = Patient(
                    id: idCtrl.text.trim(),
                    name: nameCtrl.text.trim(),
                    age: int.tryParse(ageCtrl.text) ?? 0,
                    gender: gender,
                    phone: phoneCtrl.text.trim(),
                  );
                  await AppState.instance.persistPatient(newP);
                  widget.onStateChanged();
                  onPatientCreated(newP.id);
                  if (mounted) Navigator.pop(ctx);
                }
              },
              child: const Text('Save & Select'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAdmitDialog(HospitalBed bed) {
    String? selectedPatientId;
    final reasonCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          title: Text('Admit Inpatient to ${bed.bedId} (${bed.roomName})'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        decoration: const InputDecoration(labelText: 'Select Registered Patient'),
                        value: selectedPatientId,
                        items: AppState.instance.patients.map((p) {
                          return DropdownMenuItem(value: p.id, child: Text('${p.name} (${p.id})'));
                        }).toList(),
                        onChanged: (val) => setDlgState(() => selectedPatientId = val),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Register New Patient',
                      icon: const Icon(Icons.person_add),
                      onPressed: () {
                        _showCreatePatientDialog((newId) {
                          setDlgState(() => selectedPatientId = newId);
                        });
                      },
                    )
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  decoration: const InputDecoration(labelText: 'Admission Reason / Admitting Diagnosis'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (selectedPatientId != null && reasonCtrl.text.isNotEmpty) {
                  final patient = AppState.instance.patients.firstWhere((p) => p.id == selectedPatientId);
                  final record = AdmissionHistory(
                    admittedOn: DateTime.now(),
                    reason: reasonCtrl.text.trim(),
                    roomBedNumber: '${bed.roomName} (${bed.bedId})',
                  );
                  patient.admissions.add(record);

                  bed.occupiedPatientId = selectedPatientId;
                  bed.admittedAt = DateTime.now();

                  await AppState.instance.persistPatient(patient);
                  await AppState.instance.persistBed(bed);

                  setState(() {});
                  widget.onStateChanged();
                  if (mounted) Navigator.pop(ctx);
                }
              },
              child: const Text('Admit Patient'),
            )
          ],
        ),
      ),
    );
  }

  void _dischargePatient(HospitalBed bed) async {
    if (bed.occupiedPatientId == null) return;
    final patient = AppState.instance.patients.firstWhere((p) => p.id == bed.occupiedPatientId);
    if (patient.admissions.isNotEmpty) {
      patient.admissions.last.dischargedOn = DateTime.now();
    }
    bed.occupiedPatientId = null;
    bed.admittedAt = null;

    await AppState.instance.persistPatient(patient);
    await AppState.instance.persistBed(bed);

    setState(() {});
    widget.onStateChanged();
  }

  void _deleteBedConfirmation(HospitalBed bed) {
    if (bed.occupiedPatientId != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bed is currently occupied. Discharge the patient prior to deletion.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Bed Confirmation'),
        content: Text('Are you sure you want to permanently remove ${bed.bedId} (${bed.roomName})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await AppState.instance.removeBed(bed);
              setState(() {});
              widget.onStateChanged();
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('Delete Bed', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Treatment & Live Status Modal
  void _openTreatmentStatusDialog(HospitalBed bed, Patient patient) {
    if (patient.admissions.isEmpty) return;
    final activeAdmission = patient.admissions.last;

    final itemTitleCtrl = TextEditingController();
    final timeNoteCtrl = TextEditingController();
    String itemType = 'Saline Bottle';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          final pendingItems = activeAdmission.treatments.where((t) => !t.isCompleted).toList();
          final completedItems = activeAdmission.treatments.where((t) => t.isCompleted).toList();

          return AlertDialog(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.medication_liquid_outlined, color: Colors.teal),
                    const SizedBox(width: 8),
                    Text('${patient.name} - Inpatient Care & Procedure Chart'),
                  ],
                ),
                Text('${bed.roomName} (${bed.bedId})', style: const TextStyle(fontSize: 14, color: Colors.black54)),
              ],
            ),
            content: SizedBox(
              width: 750,
              height: 520,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Left side: Add new treatment item
                  Expanded(
                    flex: 4,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Log New Order / Infusion / Dose', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: itemType,
                            decoration: const InputDecoration(labelText: 'Administration Type', border: OutlineInputBorder()),
                            items: const [
                              DropdownMenuItem(value: 'Saline Bottle', child: Text('IV Infusion / Bottle')),
                              DropdownMenuItem(value: 'Injection (IV/IM)', child: Text('Injection (IV/IM/SC)')),
                              DropdownMenuItem(value: 'Oral Medicine', child: Text('Oral Medication (Tab/Cap)')),
                              DropdownMenuItem(value: 'Nebulization', child: Text('Nebulization Therapy')),
                            ],
                            onChanged: (v) => setDlgState(() => itemType = v ?? 'Saline Bottle'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: itemTitleCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Item / Dosage (e.g., RL 500ml + MVI / Ceftriaxone 1g)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: timeNoteCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Schedule Time (e.g., 11:30 AM / Continuous Infusion)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                if (itemTitleCtrl.text.trim().isNotEmpty) {
                                  final newItem = TreatmentItem(
                                    id: 'TR_${DateTime.now().millisecondsSinceEpoch}',
                                    title: itemTitleCtrl.text.trim(),
                                    type: itemType,
                                    scheduledTime: timeNoteCtrl.text.trim().isEmpty ? 'Immediate / Running' : timeNoteCtrl.text.trim(),
                                    isCompleted: false,
                                  );

                                  activeAdmission.treatments.add(newItem);
                                  await AppState.instance.persistPatient(patient);

                                  itemTitleCtrl.clear();
                                  timeNoteCtrl.clear();
                                  setDlgState(() {});
                                  setState(() {});
                                  widget.onStateChanged();
                                }
                              },
                              icon: const Icon(Icons.add_task),
                              label: const Text('Add to Schedule'),
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Right side: Active & Completed Lists
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Pending Section
                          Row(
                            children: [
                              const Icon(Icons.timelapse, color: Colors.orange, size: 20),
                              const SizedBox(width: 6),
                              Text('Pending / In-Progress Orders (${pendingItems.length}):',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (pendingItems.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(12),
                              width: double.infinity,
                              decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(6)),
                              child: const Text('All scheduled orders administered. No pending tasks.', style: TextStyle(color: Colors.green)),
                            )
                          else
                            ...pendingItems.map((item) {
                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                color: Colors.amber.shade50,
                                shape: RoundedRectangleBorder(
                                  side: BorderSide(color: Colors.amber.shade400),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: ListTile(
                                  leading: Checkbox(
                                    value: item.isCompleted,
                                    onChanged: (val) async {
                                      item.isCompleted = true;
                                      item.givenAt = DateTime.now();
                                      await AppState.instance.persistPatient(patient);
                                      setDlgState(() {});
                                      setState(() {});
                                      widget.onStateChanged();
                                    },
                                  ),
                                  title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text('Type: ${item.type} | Scheduled: ${item.scheduledTime}'),
                                  trailing: ElevatedButton(
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
                                    onPressed: () async {
                                      item.isCompleted = true;
                                      item.givenAt = DateTime.now();
                                      await AppState.instance.persistPatient(patient);
                                      setDlgState(() {});
                                      setState(() {});
                                      widget.onStateChanged();
                                    },
                                    child: const Text('Administer'),
                                  ),
                                ),
                              );
                            }),

                          const Divider(height: 28),

                          // Completed Section
                          Row(
                            children: [
                              const Icon(Icons.check_circle, color: Colors.green, size: 20),
                              const SizedBox(width: 6),
                              Text('Administered Orders (${completedItems.length}):',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (completedItems.isEmpty)
                            const Text('No medication or procedures logged as administered yet.', style: TextStyle(color: Colors.black54))
                          else
                            ...completedItems.map((item) {
                              return Card(
                                margin: const EdgeInsets.only(bottom: 6),
                                color: Colors.grey.shade100,
                                child: ListTile(
                                  dense: true,
                                  leading: const Icon(Icons.done_all, color: Colors.green),
                                  title: Text(item.title, style: const TextStyle(decoration: TextDecoration.lineThrough)),
                                  subtitle: Text('Given At: ${item.givenAt?.toString().substring(11, 16) ?? "Done"} (${item.type})'),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.undo, color: Colors.grey, size: 18),
                                    tooltip: 'Revert to Pending',
                                    onPressed: () async {
                                      item.isCompleted = false;
                                      item.givenAt = null;
                                      await AppState.instance.persistPatient(patient);
                                      setDlgState(() {});
                                      setState(() {});
                                      widget.onStateChanged();
                                    },
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final beds = AppState.instance.beds;
    final patients = AppState.instance.patients;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Ward & Inpatient Bed Occupancy',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            ElevatedButton.icon(
              onPressed: _showAddBedDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add Bed'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: beds.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.hotel_outlined, size: 64, color: Colors.grey),
                const SizedBox(height: 12),
                const Text('No hospital beds configured yet.', style: TextStyle(fontSize: 16, color: Colors.black54)),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: _showAddBedDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Configure First Bed'),
                )
              ],
            ),
          )
              : GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 1.25,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: beds.length,
            itemBuilder: (context, index) {
              final bed = beds[index];
              final isOccupied = bed.occupiedPatientId != null;
              Patient? occupiedPatient;
              AdmissionHistory? activeAdmission;

              if (isOccupied) {
                try {
                  occupiedPatient = patients.firstWhere((p) => p.id == bed.occupiedPatientId);
                  if (occupiedPatient.admissions.isNotEmpty) {
                    activeAdmission = occupiedPatient.admissions.last;
                  }
                } catch (_) {}
              }

              final pendingTreatments = activeAdmission?.treatments.where((t) => !t.isCompleted).toList() ?? [];

              return Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isOccupied ? Colors.red.shade300 : Colors.green.shade300,
                    width: 2,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    if (isOccupied && occupiedPatient != null) {
                      _openTreatmentStatusDialog(bed, occupiedPatient);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              bed.bedId,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                            ),
                            Row(
                              children: [
                                Chip(
                                  label: Text(
                                    isOccupied ? 'Occupied' : 'Available',
                                    style: TextStyle(
                                      color: isOccupied ? Colors.red.shade900 : Colors.green.shade900,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  backgroundColor: isOccupied ? Colors.red.shade50 : Colors.green.shade50,
                                ),
                                if (!isOccupied)
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.grey, size: 20),
                                    tooltip: 'Delete Bed',
                                    onPressed: () => _deleteBedConfirmation(bed),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        Text('Ward: ${bed.roomName}', style: TextStyle(color: Colors.grey.shade700)),
                        const Spacer(),
                        if (isOccupied && occupiedPatient != null) ...[
                          Text(
                            'Patient: ${occupiedPatient.name} (${occupiedPatient.id})',
                            style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black87),
                          ),
                          Text(
                            'Admitted: ${bed.admittedAt?.toString().substring(0, 16) ?? ''}',
                            style: const TextStyle(fontSize: 11, color: Colors.black54),
                          ),
                          const SizedBox(height: 6),
                          // Treatment Live Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: pendingTreatments.isNotEmpty ? Colors.amber.shade100 : Colors.green.shade100,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  pendingTreatments.isNotEmpty ? Icons.medication_liquid : Icons.check_circle,
                                  size: 14,
                                  color: pendingTreatments.isNotEmpty ? Colors.brown : Colors.green.shade800,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  pendingTreatments.isNotEmpty
                                      ? 'Active: ${pendingTreatments.first.title} (+${pendingTreatments.length - 1} pending)'
                                      : 'All Orders Administered',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: pendingTreatments.isNotEmpty ? Colors.brown : Colors.green.shade800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                              onPressed: () => _dischargePatient(bed),
                              child: const Text('Discharge Patient'),
                            ),
                          ),
                        ] else ...[
                          const Text('Status: Ready for Admission', style: TextStyle(color: Colors.green)),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () => _showAdmitDialog(bed),
                              child: const Text('Admit Inpatient'),
                            ),
                          ),
                        ]
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}