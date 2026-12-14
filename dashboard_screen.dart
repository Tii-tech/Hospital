import 'package:flutter/material.dart';
import '../data/app_state.dart';

class DashboardScreen extends StatelessWidget {
  final Function(int) onNavigate;

  const DashboardScreen({super.key, required this.onNavigate});

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month && date.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final patients = AppState.instance.patients;
    final beds = AppState.instance.beds;
    final reminders = AppState.instance.reminders;

    // 1. Total Registered Patients
    final totalPatientsCount = patients.length;

    // 2. Today's Consultations / OPD Visits
    int todayOpdCount = 0;
    for (var p in patients) {
      for (var v in p.visits) {
        if (_isToday(v.date)) {
          todayOpdCount++;
        }
      }
    }

    // 3. Current Inpatients (Occupied Beds)
    final occupiedBedsCount = beds.where((b) => b.occupiedPatientId != null).length;
    final availableBedsCount = beds.length - occupiedBedsCount;

    // 4. Today's Medication Reminders
    final todayReminders = reminders.where((r) => _isToday(r.dueTime)).toList();
    final todayRemindersCount = todayReminders.length;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hospital Dashboard',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                  Text(
                    'Real-time overview and daily clinical activity metrics',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.teal.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today, size: 16, color: Colors.teal),
                    const SizedBox(width: 8),
                    Text(
                      'Date: ${DateTime.now().toString().substring(0, 10)}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 4 Key Performance Indicator (KPI) Cards
          Row(
            children: [
              Expanded(
                child: _buildMetricCard(
                  title: 'Total Patients',
                  count: '$totalPatientsCount',
                  icon: Icons.people,
                  color: Colors.blue.shade700,
                  bgColor: Colors.blue.shade50,
                  onTap: () => onNavigate(2), // Patients Screen
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildMetricCard(
                  title: "Today's OPD Visits",
                  count: '$todayOpdCount',
                  icon: Icons.medical_services,
                  color: Colors.teal.shade700,
                  bgColor: Colors.teal.shade50,
                  onTap: () => onNavigate(3), // Doctor Desk Screen
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildMetricCard(
                  title: 'Admitted Inpatients',
                  count: '$occupiedBedsCount',
                  icon: Icons.hotel,
                  color: Colors.deepOrange.shade700,
                  bgColor: Colors.deepOrange.shade50,
                  onTap: () => onNavigate(1), // Rooms & Beds Screen
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildMetricCard(
                  title: "Today's Doses / Alerts",
                  count: '$todayRemindersCount',
                  icon: Icons.alarm,
                  color: Colors.purple.shade700,
                  bgColor: Colors.purple.shade50,
                  onTap: () => onNavigate(6), // Reminders Screen
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),

          // Secondary Section
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left: Ward & Bed Status Panel
              Expanded(
                flex: 5,
                child: Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(18.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Ward & Bed Live Occupancy',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            TextButton(
                              onPressed: () => onNavigate(1),
                              child: const Text('Manage Beds →'),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.green.shade200),
                                ),
                                child: Column(
                                  children: [
                                    const Text(
                                      'Available Beds',
                                      style: TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$availableBedsCount',
                                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.green),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.red.shade200),
                                ),
                                child: Column(
                                  children: [
                                    const Text(
                                      'Occupied Beds',
                                      style: TextStyle(fontSize: 12, color: Colors.red, fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '$occupiedBedsCount',
                                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.red),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text('Currently Admitted Patients:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 8),
                        if (occupiedBedsCount == 0)
                          Container(
                            padding: const EdgeInsets.all(16),
                            alignment: Alignment.center,
                            child: const Text('No inpatients currently admitted.', style: TextStyle(color: Colors.grey)),
                          )
                        else
                          ...beds.where((b) => b.occupiedPatientId != null).take(3).map((b) {
                            final p = patients.firstWhere((pt) => pt.id == b.occupiedPatientId);
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const CircleAvatar(
                                radius: 14,
                                backgroundColor: Color(0xFF0F766E),
                                child: Icon(Icons.bed, size: 16, color: Colors.white),
                              ),
                              title: Text('${p.name} (${b.bedId})', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('Ward: ${b.roomName} | Admitted: ${b.admittedAt?.toString().substring(0, 10)}'),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),

              // Right: Today's Scheduled Reminders & Quick Actions
              Expanded(
                flex: 5,
                child: Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(18.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Today's Medication Schedule",
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            TextButton(
                              onPressed: () => onNavigate(6),
                              child: const Text('View All →'),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        if (todayReminders.isEmpty)
                          Container(
                            height: 140,
                            alignment: Alignment.center,
                            child: const Text('No medication doses scheduled for today.', style: TextStyle(color: Colors.grey)),
                          )
                        else
                          ...todayReminders.take(3).map((r) {
                            String pName = r.patientId;
                            try {
                              pName = patients.firstWhere((pt) => pt.id == r.patientId).name;
                            } catch (_) {}

                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                r.isTriggered ? Icons.check_circle : Icons.access_time_filled,
                                color: r.isTriggered ? Colors.green : Colors.deepOrange,
                              ),
                              title: Text('${r.medicineName} -> $pName', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('Time: ${r.dueTime.toString().substring(11, 16)} | Status: ${r.isTriggered ? "Administered" : "Pending"}'),
                            );
                          }),
                        const Divider(height: 20),

                        // Quick Navigation Actions
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => onNavigate(2),
                                icon: const Icon(Icons.person_add, size: 16),
                                label: const Text('New Patient', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => onNavigate(3),
                                icon: const Icon(Icons.edit_note, size: 16),
                                label: const Text('OPD Desk', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => onNavigate(4),
                                icon: const Icon(Icons.receipt, size: 16),
                                label: const Text('New Invoice', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String count,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    count,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}