import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import '../data/app_state.dart';
import '../models/patient_model.dart';

class ReportUploadScreen extends StatefulWidget {
  final VoidCallback onStateChanged;

  const ReportUploadScreen({super.key, required this.onStateChanged});

  @override
  State<ReportUploadScreen> createState() => _ReportUploadScreenState();
}

class _ReportUploadScreenState extends State<ReportUploadScreen> {
  final _searchCtrl = TextEditingController();
  final _reportNameCtrl = TextEditingController();
  Patient? _selectedPatient;
  String? _selectedFilePath;

  Future<void> _pickReportFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
      dialogTitle: 'Select Diagnostic Report (PDF / Image)',
    );

    if (result != null && result.files.single.path != null) {
      setState(() {
        _selectedFilePath = result.files.single.path;
        if (_reportNameCtrl.text.trim().isEmpty) {
          _reportNameCtrl.text = p.basenameWithoutExtension(_selectedFilePath!);
        }
      });
    }
  }

  Future<void> _uploadAndSaveReport() async {
    if (_selectedPatient == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a patient first.')),
      );
      return;
    }

    final title = _reportNameCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the report title / investigation name.')),
      );
      return;
    }

    String permanentPath = '';
    if (_selectedFilePath != null && _selectedFilePath!.isNotEmpty) {
      final docDir = await getApplicationDocumentsDirectory();
      final reportsDir = Directory(p.join(docDir.path, 'patient_reports'));
      if (!await reportsDir.exists()) {
        await reportsDir.create(recursive: true);
      }

      final ext = p.extension(_selectedFilePath!);
      final newFileName = '${_selectedPatient!.id}_${DateTime.now().millisecondsSinceEpoch}$ext';
      final savedFile = await File(_selectedFilePath!).copy(p.join(reportsDir.path, newFileName));
      permanentPath = savedFile.path;
    }

    final newReport = LabReport(
      id: 'REP_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      filePath: permanentPath,
      uploadedAt: DateTime.now(),
    );

    _selectedPatient!.labReports.add(newReport);
    await AppState.instance.persistPatient(_selectedPatient!);

    setState(() {
      _reportNameCtrl.clear();
      _selectedFilePath = null;
    });

    widget.onStateChanged();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Diagnostic report uploaded and linked successfully!')),
      );
    }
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

  void _viewReport(LabReport report) {
    if (report.filePath.isEmpty || !File(report.filePath).existsSync()) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(report.title),
          content: Text(
            'The local file is unavailable or missing from storage.\nUploaded on: ${report.uploadedAt.toString().substring(0, 16)}',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ],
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

  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.toLowerCase().trim();
    final patients = AppState.instance.patients.where((p) {
      return p.name.toLowerCase().contains(query) || p.id.toLowerCase().contains(query) || p.phone.contains(query);
    }).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Left Column: Patient Search
        Expanded(
          flex: 4,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Patient Directory', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search by Name, ID or Phone...',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: patients.length,
                      itemBuilder: (context, idx) {
                        final p = patients[idx];
                        final isSelected = _selectedPatient?.id == p.id;
                        return ListTile(
                          selected: isSelected,
                          selectedTileColor: Colors.teal.shade50,
                          title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('ID: ${p.id} | Attached Reports: ${p.labReports.length}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => setState(() => _selectedPatient = p),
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
        // Right Column: Upload Form & Existing Reports
        Expanded(
          flex: 6,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: _selectedPatient == null
                  ? const Center(
                child: Text(
                  'Select a patient from the directory to manage or upload diagnostic reports.',
                  style: TextStyle(fontSize: 16, color: Colors.black45),
                ),
              )
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Diagnostic Records: ${_selectedPatient!.name}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      Chip(label: Text('ID: ${_selectedPatient!.id}')),
                    ],
                  ),
                  const Divider(height: 24),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Attach New Diagnostic Report:', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              flex: 6,
                              child: TextField(
                                controller: _reportNameCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Report Title / Investigation (e.g., CBC Blood Panel / Chest X-Ray)',
                                  border: OutlineInputBorder(),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: _pickReportFile,
                              icon: const Icon(Icons.attach_file),
                              label: const Text('Browse File'),
                            ),
                          ],
                        ),
                        if (_selectedFilePath != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.check_circle, color: Colors.green, size: 16),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Selected File: ${p.basename(_selectedFilePath!)}',
                                  style: const TextStyle(fontSize: 12, color: Colors.teal, fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 16, color: Colors.red),
                                onPressed: () => setState(() => _selectedFilePath = null),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 42,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).primaryColor,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _uploadAndSaveReport,
                            icon: const Icon(Icons.cloud_upload_outlined),
                            label: const Text('Upload & Save Report', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Attached Diagnostic Reports:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('Click to inspect document', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Expanded(
                    child: _selectedPatient!.labReports.isEmpty
                        ? const Center(child: Text('No diagnostic reports attached for this patient.'))
                        : ListView.separated(
                      itemCount: _selectedPatient!.labReports.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final report = _selectedPatient!.labReports[idx];
                        final isPdf = report.filePath.toLowerCase().endsWith('.pdf');
                        final hasFile = report.filePath.isNotEmpty && File(report.filePath).existsSync();

                        return Card(
                          elevation: 0,
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                          child: ListTile(
                            leading: Icon(
                              isPdf ? Icons.picture_as_pdf : Icons.image,
                              color: isPdf ? Colors.red : Colors.blue,
                              size: 32,
                            ),
                            title: Text(report.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              'Uploaded: ${report.uploadedAt.toString().substring(0, 16)} ${hasFile ? "• File Attached" : ""}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.teal.shade50,
                                    foregroundColor: Colors.teal.shade900,
                                    elevation: 0,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.visibility, size: 16),
                                  label: const Text('View'),
                                  onPressed: () => _viewReport(report),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.grey, size: 20),
                                  tooltip: 'Delete Report',
                                  onPressed: () async {
                                    _selectedPatient!.labReports.removeAt(idx);
                                    await AppState.instance.persistPatient(_selectedPatient!);
                                    setState(() {});
                                    widget.onStateChanged();
                                  },
                                ),
                              ],
                            ),
                            onTap: () => _viewReport(report),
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