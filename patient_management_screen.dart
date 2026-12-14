import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:path/path.dart' as p;
import '../data/app_state.dart';
import '../models/patient_model.dart';
import '../models/bill_model.dart';

class PatientManagementScreen extends StatefulWidget {
  final VoidCallback onStateChanged;

  const PatientManagementScreen({super.key, required this.onStateChanged});

  @override
  State<PatientManagementScreen> createState() => _PatientManagementScreenState();
}

class _PatientManagementScreenState extends State<PatientManagementScreen> {
  final _searchCtrl = TextEditingController();
  Patient? _selectedPatient;

  void _showAddPatientDialog() {
    final idCtrl = TextEditingController(text: 'P${1000 + AppState.instance.patients.length + 1}');
    final nameCtrl = TextEditingController();
    final ageCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    String gender = 'Male';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) => AlertDialog(
          title: const Text('New Patient Registration'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: idCtrl, decoration: const InputDecoration(labelText: 'Patient ID / UHID')),
                  const SizedBox(height: 10),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ageCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Age (Years)'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: gender,
                    decoration: const InputDecoration(labelText: 'Gender'),
                    items: ['Male', 'Female', 'Other']
                        .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                        .toList(),
                    onChanged: (v) => setDlgState(() => gender = v ?? 'Male'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Contact Number'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.isNotEmpty) {
                  final newP = Patient(
                    id: idCtrl.text.trim(),
                    name: nameCtrl.text.trim(),
                    age: int.tryParse(ageCtrl.text) ?? 0,
                    gender: gender,
                    phone: phoneCtrl.text.trim(),
                  );

                  await AppState.instance.persistPatient(newP);
                  setState(() {
                    _selectedPatient = newP;
                  });
                  widget.onStateChanged();
                  if (mounted) Navigator.pop(ctx);
                }
              },
              child: const Text('Register Patient'),
            ),
          ],
        ),
      ),
    );
  }

  // In-App PDF Popup Dialog using PdfPreview
  void _openPdfPopup(String filePath, String title) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        child: Container(
          width: 900,
          height: 680,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.picture_as_pdf, color: Colors.white),
                        const SizedBox(width: 8),
                        Text(
                          title,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(ctx),
                    )
                  ],
                ),
              ),
              Expanded(
                child: PdfPreview(
                  build: (format) async => await File(filePath).readAsBytes(),
                  allowPrinting: true,
                  allowSharing: false,
                  canChangeOrientation: false,
                  canChangePageFormat: false,
                  canDebug: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // View Lab Report
  void _viewReport(LabReport report) {
    if (report.filePath.isEmpty || !File(report.filePath).existsSync()) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(report.title),
          content: Text('The local file is unavailable or missing.\nDate: ${report.uploadedAt.toString().substring(0, 16)}'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
        ),
      );
      return;
    }

    final ext = p.extension(report.filePath).toLowerCase();

    if (ext == '.pdf') {
      _openPdfPopup(report.filePath, report.title);
    } else {
      showDialog(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(report.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                  ],
                ),
              ),
              Flexible(
                child: Container(
                  color: Colors.black87,
                  child: InteractiveViewer(
                    child: Image.file(File(report.filePath)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  // Print PDF Prescription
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
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('HOSPITAL HEALTHCARE & CLINIC', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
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
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.circular(4)),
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
                    pw.Expanded(child: pw.Text(diagnosis, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900))),
                  ],
                ),
                pw.SizedBox(height: 12),
              ],
              pw.Text('Rx (Prescribed Medications):', style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
              pw.SizedBox(height: 6),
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
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Timing', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Duration', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                    ],
                  ),
                  ...medicines.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final parts = entry.value.split(' | ');
                    return pw.TableRow(
                      children: [
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('$idx', style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(parts[0], style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(parts.length > 1 ? parts[1] : '-', style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(parts.length > 2 ? parts[2] : '-', style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(parts.length > 3 ? parts[3] : '-', style: const pw.TextStyle(fontSize: 10))),
                      ],
                    );
                  }),
                ],
              ),
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Instructions: Take medicines as prescribed.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                      pw.Text('Report any adverse reactions or allergies immediately.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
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

  // Print Bill Invoice
  Future<void> _printBillInvoice(PatientBill bill, Patient patient) async {
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('HOSPITAL HEALTHCARE & CLINIC', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800)),
                      pw.Text('Multi-Speciality Hospital & Research Center', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                      pw.Text('Phone: +91 98765 43210 | GSTIN: 24AAAAA0000A1Z5', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('TAX INVOICE', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColors.teal)),
                      pw.Text('Invoice No: ${bill.id}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                      pw.Text('Date: ${bill.date.toString().substring(0, 16)}', style: const pw.TextStyle(fontSize: 10)),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 10),
              pw.Divider(thickness: 2, color: PdfColors.teal800),
              pw.SizedBox(height: 8),
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.circular(4)),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Patient Name: ${patient.name}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12)),
                    pw.Text('Age/Sex: ${patient.age} Y / ${patient.gender}', style: const pw.TextStyle(fontSize: 11)),
                    pw.Text('Phone: ${patient.phone}', style: const pw.TextStyle(fontSize: 11)),
                    pw.Text('UHID / ID: ${patient.id}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: pw.BoxDecoration(
                  color: PdfColors.teal50,
                  borderRadius: pw.BorderRadius.circular(4),
                  border: pw.Border.all(color: PdfColors.teal200),
                ),
                child: pw.Row(
                  children: [
                    pw.Text('Treatment / Billing Reason: ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: PdfColors.teal900)),
                    pw.Expanded(
                      child: pw.Text(bill.diagnosisReason, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.black)),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                columnWidths: {
                  0: const pw.FlexColumnWidth(0.8),
                  1: const pw.FlexColumnWidth(5),
                  2: const pw.FlexColumnWidth(2),
                  3: const pw.FlexColumnWidth(1.2),
                  4: const pw.FlexColumnWidth(2),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('#', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Particular / Treatment Description', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Rate (Rs.)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Qty', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Amount (Rs.)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                    ],
                  ),
                  ...bill.items.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final it = entry.value;
                    return pw.TableRow(
                      children: [
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('$idx', style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(it.description, style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(it.amount.toStringAsFixed(2), style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${it.quantity}', style: const pw.TextStyle(fontSize: 10))),
                        pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(it.total.toStringAsFixed(2), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10))),
                      ],
                    );
                  }),
                ],
              ),
              pw.SizedBox(height: 16),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Payment Mode: ${bill.paymentMode}', style: const pw.TextStyle(fontSize: 11)),
                      pw.Text('Payment Status: ${bill.paymentStatus.toUpperCase()}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: bill.paymentStatus == 'Paid' ? PdfColors.green800 : PdfColors.red800)),
                    ],
                  ),
                  pw.Container(
                    width: 220,
                    child: pw.Column(
                      children: [
                        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                          pw.Text('Sub Total:'),
                          pw.Text('Rs. ${bill.subtotal.toStringAsFixed(2)}'),
                        ]),
                        pw.SizedBox(height: 4),
                        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                          pw.Text('Discount:'),
                          pw.Text('- Rs. ${bill.discount.toStringAsFixed(2)}'),
                        ]),
                        pw.Divider(),
                        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                          pw.Text('Net Amount Paid:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13)),
                          pw.Text('Rs. ${bill.grandTotal.toStringAsFixed(2)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13, color: PdfColors.teal800)),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Note: Computer-generated hospital invoice.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                  pw.Column(
                    children: [
                      pw.Container(width: 140, height: 1, color: PdfColors.grey600),
                      pw.SizedBox(height: 4),
                      pw.Text('Authorized Signature', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Invoice_${patient.name}_${bill.id}.pdf',
    );
  }

  // Bill Details Dialog
  void _showBillDetailsDialog(PatientBill bill, Patient patient) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.receipt_long, color: Colors.teal),
                const SizedBox(width: 8),
                Text('Invoice Details - ${bill.id}'),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(ctx),
            )
          ],
        ),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.teal.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Patient: ${patient.name} (${patient.id})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          Text('Date: ${bill.date.toString().substring(0, 16)}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text('Reason / Diagnosis: ${bill.diagnosisReason}', style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.teal)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text('Payment Mode: ${bill.paymentMode}', style: const TextStyle(fontSize: 12)),
                          const SizedBox(width: 16),
                          Chip(
                            label: Text(
                              bill.paymentStatus,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: bill.paymentStatus == 'Paid' ? Colors.green.shade900 : Colors.red.shade900,
                              ),
                            ),
                            backgroundColor: bill.paymentStatus == 'Paid' ? Colors.green.shade100 : Colors.red.shade100,
                          ),
                        ],
                      )
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Billed Items & Services:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 8),
                Table(
                  border: TableBorder.all(color: Colors.grey.shade300),
                  columnWidths: const {
                    0: FlexColumnWidth(1),
                    1: FlexColumnWidth(5),
                    2: FlexColumnWidth(2),
                    3: FlexColumnWidth(1.2),
                    4: FlexColumnWidth(2),
                  },
                  children: [
                    TableRow(
                      decoration: BoxDecoration(color: Colors.grey.shade200),
                      children: const [
                        Padding(padding: EdgeInsets.all(8), child: Text('#', style: TextStyle(fontWeight: FontWeight.bold))),
                        Padding(padding: EdgeInsets.all(8), child: Text('Particulars / Services', style: TextStyle(fontWeight: FontWeight.bold))),
                        Padding(padding: EdgeInsets.all(8), child: Text('Rate (₹)', style: TextStyle(fontWeight: FontWeight.bold))),
                        Padding(padding: EdgeInsets.all(8), child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold))),
                        Padding(padding: EdgeInsets.all(8), child: Text('Total (₹)', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                    ),
                    ...bill.items.asMap().entries.map((entry) {
                      final idx = entry.key + 1;
                      final item = entry.value;
                      return TableRow(
                        children: [
                          Padding(padding: const EdgeInsets.all(8), child: Text('$idx')),
                          Padding(padding: const EdgeInsets.all(8), child: Text(item.description, style: const TextStyle(fontWeight: FontWeight.w500))),
                          Padding(padding: const EdgeInsets.all(8), child: Text('₹ ${item.amount.toStringAsFixed(2)}')),
                          Padding(padding: const EdgeInsets.all(8), child: Text('${item.quantity}')),
                          Padding(padding: const EdgeInsets.all(8), child: Text('₹ ${item.total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold))),
                        ],
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 250,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Subtotal:'),
                            Text('₹ ${bill.subtotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Discount:'),
                            Text('- ₹ ${bill.discount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.red)),
                          ],
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Net Total:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                            Text('₹ ${bill.grandTotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.teal)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          OutlinedButton.icon(
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Print Invoice'),
            onPressed: () {
              Navigator.pop(ctx);
              _printBillInvoice(bill, patient);
            },
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAdmissionTreatmentsDialog(AdmissionHistory adm) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.history_edu, color: Colors.teal),
                const SizedBox(width: 8),
                Text('Inpatient Treatment Chart (${adm.roomBedNumber})'),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(ctx),
            )
          ],
        ),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Reason for Admission: ${adm.reason}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 4),
                      Text(
                        'Duration: ${adm.admittedOn.toString().substring(0, 16)} to ${adm.dischargedOn != null ? adm.dischargedOn.toString().substring(0, 16) : "Currently Inpatient (Active)"}',
                        style: const TextStyle(fontSize: 12, color: Colors.black87),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.medication_liquid, color: Colors.teal, size: 20),
                    const SizedBox(width: 6),
                    Text(
                      'Administered Treatments & Drips (${adm.treatments.length}):',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (adm.treatments.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Center(
                      child: Text(
                        'No treatment or medication administration logs recorded for this admission.',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                  )
                else
                  ...adm.treatments.map((t) {
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(
                          color: t.isCompleted ? Colors.green.shade300 : Colors.orange.shade300,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListTile(
                        leading: Icon(
                          t.isCompleted ? Icons.check_circle : Icons.pending,
                          color: t.isCompleted ? Colors.green : Colors.orange,
                          size: 28,
                        ),
                        title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          'Type: ${t.type} | Schedule: ${t.scheduledTime}\n${t.isCompleted ? "Administered At: ${t.givenAt?.toString().substring(0, 16) ?? 'Completed'}" : "Status: Pending"}',
                          style: TextStyle(
                            fontSize: 12,
                            color: t.isCompleted ? Colors.green.shade800 : Colors.deepOrange,
                          ),
                        ),
                        trailing: Chip(
                          label: Text(
                            t.isCompleted ? 'Administered' : 'Pending',
                            style: TextStyle(
                              fontSize: 11,
                              color: t.isCompleted ? Colors.green.shade900 : Colors.orange.shade900,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          backgroundColor: t.isCompleted ? Colors.green.shade50 : Colors.orange.shade50,
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.toLowerCase();
    final filtered = AppState.instance.patients.where((p) {
      return p.name.toLowerCase().contains(query) || p.id.toLowerCase().contains(query) || p.phone.contains(query);
    }).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Column: Patient Directory
        Expanded(
          flex: 4,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Patient Directory', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.person_add, size: 18),
                        label: const Text('New Patient'),
                        onPressed: _showAddPatientDialog,
                      )
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search by Name, ID or Phone...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final p = filtered[i];
                        final isSelected = _selectedPatient?.id == p.id;
                        return ListTile(
                          selected: isSelected,
                          selectedTileColor: Colors.teal.shade50,
                          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('ID: ${p.id} | ${p.gender}, ${p.age} Y | Ph: ${p.phone}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => setState(() => _selectedPatient = p),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        // Right Column: Complete Medical Records & History
        Expanded(
          flex: 6,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: _selectedPatient == null
                  ? const Center(child: Text('Select a patient from the directory to view details.'))
                  : _buildPatientDetailView(_selectedPatient!),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPatientDetailView(Patient p) {
    final patientBills = AppState.instance.bills.where((b) => b.patientId == p.id).toList().reversed.toList();

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(p.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              Chip(label: Text('Patient ID: ${p.id}')),
            ],
          ),
          Text('${p.gender}, ${p.age} Years | Phone: ${p.phone}', style: const TextStyle(color: Colors.black87)),
          const Divider(height: 24),

          // Visit & Prescription History
          const Text('OPD Consultations & Prescription History:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (p.visits.isEmpty)
            const Text('No prior OPD consultation records available.', style: TextStyle(color: Colors.grey))
          else
            ...p.visits.reversed.map((v) => Container(
              margin: const EdgeInsets.only(bottom: 12),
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Date: ${v.date.toString().substring(0, 16)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          Text('Diagnosis: ${v.diagnosis}', style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold)),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.print, size: 16),
                            label: const Text('Print Rx', style: TextStyle(fontSize: 12)),
                            onPressed: () {
                              _printPrescription(
                                patient: p,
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
                  const SizedBox(height: 6),
                  Text('Chief Complaints: ${v.complaint}'),
                  const SizedBox(height: 6),
                  const Text('Prescribed Medications:', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: v.medicines.map((m) => Chip(
                      label: Text(m, style: const TextStyle(fontSize: 12)),
                      backgroundColor: Colors.white,
                      side: BorderSide(color: Colors.grey.shade300),
                    )).toList(),
                  ),
                ],
              ),
            )),

          const Divider(height: 24),

          // Admission History
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Inpatient Admission History:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              Text('(Click to inspect treatment chart)', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ],
          ),
          const SizedBox(height: 8),
          if (p.admissions.isEmpty)
            const Text('No prior inpatient admissions recorded.', style: TextStyle(color: Colors.grey))
          else
            ...p.admissions.reversed.map((adm) {
              return Card(
                elevation: 0,
                color: Colors.amber.shade50,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: Colors.amber.shade200),
                ),
                margin: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _showAdmissionTreatmentsDialog(adm),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('Ward / Bed: ${adm.roomBedNumber}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(color: Colors.teal.shade100, borderRadius: BorderRadius.circular(4)),
                                    child: Text(
                                      '${adm.treatments.length} Procedures',
                                      style: TextStyle(fontSize: 11, color: Colors.teal.shade900, fontWeight: FontWeight.bold),
                                    ),
                                  )
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text('Reason for Admission: ${adm.reason}', style: const TextStyle(fontSize: 13)),
                              const SizedBox(height: 2),
                              Text(
                                'Period: ${adm.admittedOn.toString().substring(0, 10)} to ${adm.dischargedOn != null ? adm.dischargedOn.toString().substring(0, 10) : "Currently Admitted (Active)"}',
                                style: const TextStyle(fontSize: 12, color: Colors.black54),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.black45),
                      ],
                    ),
                  ),
                ),
              );
            }),

          const Divider(height: 24),

          // Attached Bills Section (with View and Print)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Invoices & Payment History:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              Text('${patientBills.length} Invoices', style: TextStyle(fontSize: 12, color: Colors.teal.shade700, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          if (patientBills.isEmpty)
            const Text('No invoices generated for this patient yet.', style: TextStyle(color: Colors.grey))
          else
            ...patientBills.map((bill) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: Colors.teal.shade50.withValues(alpha: 0.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: Colors.teal.shade200),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _showBillDetailsDialog(bill, p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.receipt_long, color: Colors.teal, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${bill.id} • ₹ ${bill.grandTotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text('Purpose: ${bill.diagnosisReason}', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                            Text('Date: ${bill.date.toString().substring(0, 16)} | Status: ${bill.paymentStatus} (${bill.paymentMode})', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.visibility_outlined, size: 16),
                            label: const Text('View', style: TextStyle(fontSize: 12)),
                            onPressed: () => _showBillDetailsDialog(bill, p),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.teal,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.print, size: 16),
                            label: const Text('Print', style: TextStyle(fontSize: 12)),
                            onPressed: () => _printBillInvoice(bill, p),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            )),

          const Divider(height: 24),

          // Attached Lab Reports (In-App Popup View Supported)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Laboratory & Diagnostic Reports:', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              Text('Click to inspect report', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ],
          ),
          const SizedBox(height: 8),
          if (p.labReports.isEmpty)
            const Text('No diagnostic or laboratory reports attached.', style: TextStyle(color: Colors.grey))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: p.labReports.map((r) {
                final isPdf = r.filePath.toLowerCase().endsWith('.pdf');
                return ActionChip(
                  avatar: Icon(
                    isPdf ? Icons.picture_as_pdf : Icons.image,
                    color: isPdf ? Colors.red : Colors.blue,
                    size: 18,
                  ),
                  label: Text('${r.title} (View)'),
                  onPressed: () => _viewReport(r),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}