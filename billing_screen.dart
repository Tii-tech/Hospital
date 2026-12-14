import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../data/app_state.dart';
import '../models/patient_model.dart';
import '../models/bill_model.dart';

class BillingScreen extends StatefulWidget {
  final VoidCallback onStateChanged;

  const BillingScreen({super.key, required this.onStateChanged});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final _searchCtrl = TextEditingController();
  Patient? _selectedPatient;

  final _reasonCtrl = TextEditingController(text: 'General OPD Consultation & Treatment');

  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _discountCtrl = TextEditingController(text: '0');

  String _paymentStatus = 'Paid';
  String _paymentMode = 'Cash';

  final List<BillItem> _currentItems = [];

  void _onPatientSelected(Patient p) {
    setState(() {
      _selectedPatient = p;

      if (p.admissions.isNotEmpty && p.admissions.last.dischargedOn == null) {
        _reasonCtrl.text = 'Indoor Admission Treatment (${p.admissions.last.reason})';
      } else if (p.visits.isNotEmpty) {
        _reasonCtrl.text = '${p.visits.last.diagnosis} (${p.visits.last.complaint})';
      } else {
        _reasonCtrl.text = 'General Medical Consultation & Care';
      }
    });
  }

  void _addQuickCharge(String title, double amount) {
    setState(() {
      _currentItems.add(BillItem(description: title, amount: amount, quantity: 1));
    });
  }

  void _addItem() {
    final desc = _descCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 1;

    if (desc.isEmpty || amount <= 0) return;

    setState(() {
      _currentItems.add(BillItem(description: desc, amount: amount, quantity: qty));
      _descCtrl.clear();
      _amountCtrl.clear();
      _qtyCtrl.text = '1';
    });
  }

  double get _subtotal => _currentItems.fold(0.0, (sum, it) => sum + it.total);
  double get _discount => double.tryParse(_discountCtrl.text.trim()) ?? 0.0;
  double get _grandTotal => _subtotal > _discount ? _subtotal - _discount : 0.0;

  Future<void> _saveAndPrintBill({required bool printDirectly}) async {
    if (_selectedPatient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a patient first.')),
      );
      return;
    }
    if (_currentItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add billing particulars/services.')),
      );
      return;
    }

    final reason = _reasonCtrl.text.trim().isEmpty ? 'General Medical Treatment' : _reasonCtrl.text.trim();

    final newBill = PatientBill(
      id: 'INV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      patientId: _selectedPatient!.id,
      diagnosisReason: reason,
      date: DateTime.now(),
      items: List.from(_currentItems),
      discount: _discount,
      paymentStatus: _paymentStatus,
      paymentMode: _paymentMode,
    );

    await AppState.instance.persistBill(newBill);

    if (printDirectly) {
      _printInvoicePdf(newBill, _selectedPatient!);
    }

    setState(() {
      _currentItems.clear();
      _discountCtrl.text = '0';
    });

    widget.onStateChanged();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invoice saved successfully for ${_selectedPatient!.name}!')),
      );
    }
  }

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
                            const Text('Total Amount:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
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
              _printInvoicePdf(bill, patient);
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

  Future<void> _printInvoicePdf(PatientBill bill, Patient patient) async {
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
                      pw.Text(
                        'HOSPITAL HEALTHCARE & CLINIC',
                        style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800),
                      ),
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
                    pw.Text('Treatment / Bill Reason: ', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: PdfColors.teal900)),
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
                crossAxisAlignment: pw.CrossAxisAlignment.start,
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
                  pw.Text('Note: Computer generated hospital receipt.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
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

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.toLowerCase().trim();
    final allPatients = AppState.instance.patients.reversed.toList();
    final filteredPatients = allPatients.where((p) {
      return p.name.toLowerCase().contains(query) || p.phone.contains(query) || p.id.toLowerCase().contains(query);
    }).toList();

    final patientBills = _selectedPatient == null
        ? <PatientBill>[]
        : AppState.instance.bills.where((b) => b.patientId == _selectedPatient!.id).toList().reversed.toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Billing Desk (Select Patient)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search by Name, Mobile or ID...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 170,
                    child: filteredPatients.isEmpty
                        ? const Center(child: Text('No patients found.', style: TextStyle(color: Colors.black45)))
                        : ListView.separated(
                      itemCount: filteredPatients.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final p = filteredPatients[idx];
                        final isSelected = _selectedPatient?.id == p.id;
                        return ListTile(
                          dense: true,
                          selected: isSelected,
                          selectedTileColor: Colors.teal.shade50,
                          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('Ph: ${p.phone} | ID: ${p.id}'),
                          onTap: () => _onPatientSelected(p),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Previous Invoices:', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text('${patientBills.length} Bills', style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _selectedPatient == null
                        ? const Center(child: Text('Select a patient from above.'))
                        : patientBills.isEmpty
                        ? const Center(child: Text('No previous invoices found.'))
                        : ListView.builder(
                      itemCount: patientBills.length,
                      itemBuilder: (context, idx) {
                        final bill = patientBills[idx];
                        return Card(
                          elevation: 0,
                          margin: const EdgeInsets.only(bottom: 8),
                          color: Colors.grey.shade50,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                          child: ListTile(
                            dense: true,
                            title: Text('${bill.id} - ₹ ${bill.grandTotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('${bill.diagnosisReason}\nDate: ${bill.date.toString().substring(0, 10)} | ${bill.paymentStatus} (${bill.paymentMode})'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.visibility_outlined, color: Colors.blueGrey, size: 20),
                                  tooltip: 'View Invoice',
                                  onPressed: () => _showBillDetailsDialog(bill, _selectedPatient!),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.print, color: Colors.teal, size: 20),
                                  tooltip: 'Print Invoice',
                                  onPressed: () => _printInvoicePdf(bill, _selectedPatient!),
                                ),
                              ],
                            ),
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
        const SizedBox(width: 16),
        Expanded(
          flex: 6,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: _selectedPatient == null
                  ? const Center(child: Text('Select a patient from the left to create an invoice.', style: TextStyle(fontSize: 16, color: Colors.black45)))
                  : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('New Invoice: ${_selectedPatient!.name}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        Chip(label: Text('ID: ${_selectedPatient!.id}')),
                      ],
                    ),
                    const SizedBox(height: 10),

                    TextField(
                      controller: _reasonCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Billing Purpose (Reason / Diagnosis / Treatment)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.medical_information_outlined),
                      ),
                    ),
                    const Divider(height: 24),

                    const Text('Quick Add Services:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionChip(label: const Text('+ OPD Consultation (₹ 300)'), onPressed: () => _addQuickCharge('OPD Consultation Fee', 300)),
                        ActionChip(label: const Text('+ General Ward Bed (₹ 800)'), onPressed: () => _addQuickCharge('General Ward Bed Charge (1 Day)', 800)),
                        ActionChip(label: const Text('+ ICU Bed Charge (₹ 2500)'), onPressed: () => _addQuickCharge('ICU Bed & Monitor Charge (1 Day)', 2500)),
                        ActionChip(label: const Text('+ Nursing Care (₹ 200)'), onPressed: () => _addQuickCharge('Nursing & Dressing Care', 200)),
                        ActionChip(label: const Text('+ IV Infusion Charge (₹ 150)'), onPressed: () => _addQuickCharge('IV Fluid Infusion Charges', 150)),
                      ],
                    ),
                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.grey.shade300)),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: TextField(
                              controller: _descCtrl,
                              decoration: const InputDecoration(labelText: 'Description / Service / Medication', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: _amountCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Rate (₹)', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 1,
                            child: TextField(
                              controller: _qtyCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Qty', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor, foregroundColor: Colors.white),
                            onPressed: _addItem,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    const Text('Billed Particulars:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (_currentItems.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        width: double.infinity,
                        decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                        child: const Center(child: Text('No billing items added yet.')),
                      )
                    else
                      ..._currentItems.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final it = entry.value;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          child: ListTile(
                            dense: true,
                            title: Text(it.description, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('₹ ${it.amount} x ${it.quantity}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('₹ ${it.total.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                  onPressed: () => setState(() => _currentItems.removeAt(idx)),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),

                    const SizedBox(height: 16),
                    const Divider(),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text('Status: ', style: TextStyle(fontWeight: FontWeight.bold)),
                                DropdownButton<String>(
                                  value: _paymentStatus,
                                  items: ['Paid', 'Pending'].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                                  onChanged: (v) => setState(() => _paymentStatus = v ?? 'Paid'),
                                ),
                                const SizedBox(width: 16),
                                const Text('Mode: ', style: TextStyle(fontWeight: FontWeight.bold)),
                                DropdownButton<String>(
                                  value: _paymentMode,
                                  items: ['Cash', 'Online / UPI', 'Card'].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                                  onChanged: (v) => setState(() => _paymentMode = v ?? 'Cash'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: 200,
                              child: TextField(
                                controller: _discountCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(labelText: 'Discount (₹)', border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                              ),
                            ),
                          ],
                        ),
                        Container(
                          width: 220,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.teal.shade50, borderRadius: BorderRadius.circular(8)),
                          child: Column(
                            children: [
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                const Text('Subtotal:'),
                                Text('₹ ${_subtotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                              ]),
                              const SizedBox(height: 4),
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                const Text('Discount:'),
                                Text('- ₹ ${_discount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.red)),
                              ]),
                              const Divider(),
                              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                const Text('Net Total:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                Text('₹ ${_grandTotal.toStringAsFixed(2)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Theme.of(context).primaryColor)),
                              ]),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton.icon(
                              onPressed: () => _saveAndPrintBill(printDirectly: false),
                              icon: const Icon(Icons.save),
                              label: const Text('Save Only'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 6,
                          child: SizedBox(
                            height: 46,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor, foregroundColor: Colors.white),
                              onPressed: () => _saveAndPrintBill(printDirectly: true),
                              icon: const Icon(Icons.print),
                              label: const Text('Save & Print Invoice'),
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