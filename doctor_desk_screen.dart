import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../data/app_state.dart';
import '../models/patient_model.dart';

class DoctorDeskScreen extends StatefulWidget {
  final VoidCallback onStateChanged;

  const DoctorDeskScreen({super.key, required this.onStateChanged});

  @override
  State<DoctorDeskScreen> createState() => _DoctorDeskScreenState();
}

class _DoctorDeskScreenState extends State<DoctorDeskScreen> {
  final _searchCtrl = TextEditingController();
  Patient? _activePatient;
  final _complaintCtrl = TextEditingController();
  final _diagnosisCtrl = TextEditingController();
  final _medicineCtrl = TextEditingController();
  final _daysCtrl = TextEditingController(text: '5');

  String _selectedDose = '1-0-1';
  String _selectedMealTiming = 'After Food (PC)';

  final List<String> _medicinesList = [];

  final List<String> _doseOptions = [
    '1-1-1',
    '1-0-1',
    '1-0-0',
    '0-1-0',
    '0-0-1',
    'SOS',
  ];

  final List<String> _mealOptions = [
    'After Food (PC)',
    'Before Food / Empty Stomach (AC)',
  ];

  void _addMedicine() {
    final medName = _medicineCtrl.text.trim();
    if (medName.isEmpty) return;

    final days = _daysCtrl.text.trim().isEmpty ? '5' : _daysCtrl.text.trim();
    final fullMedLine = '$medName | $_selectedDose | $_selectedMealTiming | $days Days';

    setState(() {
      _medicinesList.add(fullMedLine);
      _medicineCtrl.clear();
    });
  }

  Future<PatientVisit?> _saveConsultationCore() async {
    if (_activePatient == null) return null;
    if (_complaintCtrl.text.isEmpty && _diagnosisCtrl.text.isEmpty && _medicinesList.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter clinical consultation details.')),
      );
      return null;
    }

    final newVisit = PatientVisit(
      date: DateTime.now(),
      complaint: _complaintCtrl.text.trim(),
      diagnosis: _diagnosisCtrl.text.trim(),
      medicines: List.from(_medicinesList),
      reports: const [],
    );

    _activePatient!.visits.add(newVisit);
    await AppState.instance.persistPatient(_activePatient!);

    setState(() {
      _complaintCtrl.clear();
      _diagnosisCtrl.clear();
      _medicinesList.clear();
    });

    widget.onStateChanged();
    return newVisit;
  }

  void _saveOnly() async {
    final visit = await _saveConsultationCore();
    if (visit != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Prescription record saved successfully.')),
      );
    }
  }

  void _saveAndPrint() async {
    final patient = _activePatient;
    if (patient == null) return;

    // Snapshot of current data before clearing
    final complaint = _complaintCtrl.text.trim();
    final diagnosis = _diagnosisCtrl.text.trim();
    final medicines = List<String>.from(_medicinesList);

    if (complaint.isEmpty && diagnosis.isEmpty && medicines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter consultation details to print.')),
      );
      return;
    }

    final visit = await _saveConsultationCore();
    if (visit != null) {
      _printPrescription(
        patient: patient,
        date: visit.date,
        complaint: complaint,
        diagnosis: diagnosis,
        medicines: medicines,
      );
    }
  }

  // Print PDF Dialog & Letterhead Generator
  Future<void> _printPrescription({
    required Patient patient,
    required DateTime date,
    required String complaint,
    required String diagnosis,
    required List<String> medicines,
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Header
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'HOSPITAL HEALTHCARE & CLINIC',
                        style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800),
                      ),
                      pw.Text('Multi-Speciality OPD & Inpatient Care', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      pw.Text('Emergency Contact: +91 98765 43210', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Rx Prescription', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColors.teal)),
                      pw.Text('Date: ${date.toString().substring(0, 16)}', style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Divider(thickness: 2, color: PdfColors.teal800),
              pw.SizedBox(height: 8),

              // Patient Info Bar
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Patient: ${patient.name}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                    pw.Text('Age/Sex: ${patient.age} Y / ${patient.gender}', style: const pw.TextStyle(fontSize: 11)),
                    pw.Text('Phone: ${patient.phone}', style: const pw.TextStyle(fontSize: 11)),
                    pw.Text('UHID / ID: ${patient.id}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),

              // Diagnosis & Complaints
              if (complaint.isNotEmpty) ...[
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Chief Complaints: ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.Expanded(child: pw.Text(complaint, style: const pw.TextStyle(fontSize: 11))),
                  ],
                ),
                pw.SizedBox(height: 4),
              ],
              if (diagnosis.isNotEmpty) ...[
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Clinical Diagnosis: ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                    pw.Expanded(
                      child: pw.Text(
                        diagnosis,
                        style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 12),
              ],

              // Rx Symbol
              pw.Text('Rx (Prescribed Medications):', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
              pw.SizedBox(height: 6),

              // Medicines Table
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                columnWidths: {
                  0: const pw.FlexColumnWidth(0.8),
                  1: const pw.FlexColumnWidth(4),
                  2: const pw.FlexColumnWidth(1.8),
                  3: const pw.FlexColumnWidth(3),
                  4: const pw.FlexColumnWidth(1.6),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('#', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Medicine Name', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Dosage', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Instructions / Timing', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Duration', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                    ],
                  ),
                  ...medicines.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final parts = entry.value.split(' | ');
                    final name = parts[0];
                    final dose = parts.length > 1 ? parts[1] : '-';
                    final timing = parts.length > 2 ? parts[2] : '-';
                    final duration = parts.length > 3 ? parts[3] : '-';

                    return pw.TableRow(
                      children: [
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('$idx', style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(name, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(dose, style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(timing, style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(duration, style: const pw.TextStyle(fontSize: 10))),
                      ],
                    );
                  }),
                ],
              ),

              pw.Spacer(),

              // Footer
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Instructions: Take medicines as prescribed.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.Text('Report any adverse drug reactions or allergies immediately.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Container(width: 140, height: 1, color: PdfColors.grey600),
                      pw.SizedBox(height: 4),
                      pw.Text("Doctor's Signature", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                    ],
                  )
                ],
              )
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Prescription_${patient.name}_${date.millisecondsSinceEpoch}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.toLowerCase().trim();
    final allPatients = AppState.instance.patients.reversed.toList();

    final filteredPatients = allPatients.where((p) {
      final nameMatches = p.name.toLowerCase().contains(query);
      final phoneMatches = p.phone.contains(query);
      final idMatches = p.id.toLowerCase().contains(query);
      return nameMatches || phoneMatches || idMatches;
    }).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Column: Search & Patient List + History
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
                    'Doctor Consultation Desk',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  // Search Field for Name, Mobile or ID
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by Name, Mobile No. or ID...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                          : null,
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    query.isEmpty ? 'Recently Added Patients:' : 'Search Results (${filteredPatients.length}):',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54),
                  ),
                  const SizedBox(height: 6),
                  // List of Patients
                  SizedBox(
                    height: 180,
                    child: filteredPatients.isEmpty
                        ? Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: const Text(
                        'No matching patients found.',
                        style: TextStyle(color: Colors.black45, fontSize: 13),
                      ),
                    )
                        : ListView.separated(
                      itemCount: filteredPatients.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final p = filteredPatients[idx];
                        final isSelected = _activePatient?.id == p.id;
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          selectedTileColor: Colors.teal.shade50,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: isSelected ? Colors.teal : Colors.grey.shade200,
                            child: Icon(
                              Icons.person,
                              size: 18,
                              color: isSelected ? Colors.white : Colors.black54,
                            ),
                          ),
                          title: Text(
                            p.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          subtitle: Text(
                            'Ph: ${p.phone} | ID: ${p.id}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: isSelected
                              ? const Icon(Icons.check_circle, color: Colors.teal, size: 18)
                              : const Icon(Icons.chevron_right, size: 16),
                          onTap: () {
                            setState(() {
                              _activePatient = p;
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const Divider(height: 24),
                  // Previous Prescription History with Print Button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Previous Consultation History:',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      if (_activePatient != null)
                        Text(
                          '${_activePatient!.visits.length} Visits',
                          style: const TextStyle(fontSize: 11, color: Colors.teal, fontWeight: FontWeight.bold),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _activePatient == null
                        ? const Center(
                      child: Text(
                        'Please select a patient from the list above.',
                        style: TextStyle(color: Colors.black45),
                      ),
                    )
                        : _activePatient!.visits.isEmpty
                        ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.history_toggle_off, color: Colors.grey.shade400, size: 36),
                          const SizedBox(height: 6),
                          const Text(
                            'No previous consultations found (First Visit).',
                            style: TextStyle(color: Colors.black45, fontSize: 13),
                          ),
                        ],
                      ),
                    )
                        : ListView.builder(
                      itemCount: _activePatient!.visits.length,
                      itemBuilder: (context, idx) {
                        final v = _activePatient!.visits.reversed.toList()[idx];
                        return Card(
                          color: Colors.blueGrey.shade50,
                          margin: const EdgeInsets.only(bottom: 8),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: Colors.blueGrey.shade100),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(10.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Date: ${v.date.toString().substring(0, 10)}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                    Row(
                                      children: [
                                        Text(
                                          v.diagnosis,
                                          style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold, fontSize: 12),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: const Icon(Icons.print, size: 18, color: Colors.teal),
                                          tooltip: 'Reprint Prescription',
                                          onPressed: () {
                                            _printPrescription(
                                              patient: _activePatient!,
                                              date: v.date,
                                              complaint: v.complaint,
                                              diagnosis: v.diagnosis,
                                              medicines: v.medicines,
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Complaints: ${v.complaint}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                const SizedBox(height: 6),
                                ...v.medicines.map((m) => Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('• ', style: TextStyle(color: Colors.teal, fontWeight: FontWeight.bold)),
                                      Expanded(
                                        child: Text(
                                          m,
                                          style: const TextStyle(
                                            color: Colors.teal,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  )
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        // Right Column: New Prescription and Diagnosis Form
        Expanded(
          flex: 6,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: _activePatient == null
                  ? const Center(
                child: Text(
                  'Select a patient to prescribe medications and enter clinical notes.',
                  style: TextStyle(fontSize: 15, color: Colors.black45),
                ),
              )
                  : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Patient: ${_activePatient!.name}',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        Chip(
                          label: Text(
                            'ID: ${_activePatient!.id} | Ph: ${_activePatient!.phone}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    TextField(
                      controller: _complaintCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Chief Complaints / Symptoms',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _diagnosisCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Clinical Diagnosis / Findings',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Prescribe Medications (Rx):',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 8),

                    // Medicine Input Container with Dosage + Food Timing
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 6,
                                child: TextField(
                                  controller: _medicineCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Medication Name (e.g., Paracetamol 650mg / Azithromycin 500mg)',
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _daysCtrl,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Duration (Days)',
                                    border: OutlineInputBorder(),
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Dose Selectors (1-1-1, 1-0-1, etc.)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Text('Dosage:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: _doseOptions.map((dose) {
                                    final isSelected = _selectedDose == dose;
                                    return ChoiceChip(
                                      label: Text(
                                        dose,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: isSelected ? Colors.white : Colors.black87,
                                        ),
                                      ),
                                      selected: isSelected,
                                      selectedColor: Theme.of(context).primaryColor,
                                      onSelected: (val) {
                                        if (val) {
                                          setState(() => _selectedDose = dose);
                                        }
                                      },
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Timing Relation
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Text('Timing:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Wrap(
                                  spacing: 8,
                                  children: _mealOptions.map((meal) {
                                    final isSelected = _selectedMealTiming == meal;
                                    return ChoiceChip(
                                      avatar: Icon(
                                        meal.contains('After') ? Icons.restaurant : Icons.no_meals,
                                        size: 16,
                                        color: isSelected ? Colors.white : Colors.black54,
                                      ),
                                      label: Text(
                                        meal,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: isSelected ? Colors.white : Colors.black87,
                                        ),
                                      ),
                                      selected: isSelected,
                                      selectedColor: Colors.teal.shade700,
                                      onSelected: (val) {
                                        if (val) {
                                          setState(() => _selectedMealTiming = meal);
                                        }
                                      },
                                    );
                                  }).toList(),
                                ),
                              ),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Theme.of(context).primaryColor,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: _addMedicine,
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Add Medicine'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Prescribed list of medicines
                    if (_medicinesList.isNotEmpty) ...[
                      const Text('Prescribed Medication List:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      ..._medicinesList.map((m) {
                        final parts = m.split(' | ');
                        return Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          elevation: 0,
                          color: Colors.teal.shade50,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                            side: BorderSide(color: Colors.teal.shade200),
                          ),
                          child: ListTile(
                            dense: true,
                            leading: const Icon(Icons.medication, color: Colors.teal),
                            title: Text(
                              parts[0],
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            subtitle: Text(
                              'Dose: ${parts.length > 1 ? parts[1] : ""}  •  ${parts.length > 2 ? parts[2] : ""}  •  ${parts.length > 3 ? parts[3] : ""}',
                              style: const TextStyle(fontSize: 12, color: Colors.black87),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                              onPressed: () => setState(() => _medicinesList.remove(m)),
                            ),
                          ),
                        );
                      }),
                    ],

                    const SizedBox(height: 24),

                    // Action Buttons: Save Only AND Save & Print
                    Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Theme.of(context).primaryColor,
                                side: BorderSide(color: Theme.of(context).primaryColor, width: 1.5),
                              ),
                              onPressed: _saveOnly,
                              icon: const Icon(Icons.save_outlined),
                              label: const Text(
                                'Save Prescription',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 6,
                          child: SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Theme.of(context).primaryColor,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _saveAndPrint,
                              icon: const Icon(Icons.print, color: Colors.white),
                              label: const Text(
                                'Save & Print Prescription',
                                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}