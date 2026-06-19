import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login_screen.dart';
import 'admin/manage_users.dart';
import 'admin/manage_schedule.dart';
import 'admin/recap_absensi.dart';
import 'absen_page.dart'; // <--- 1. INI IMPORT PENTINGNYA

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Admin Dashboard"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
        actions: [
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            color: Colors.red,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              "MENU UTAMA",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),

            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
                children: [
                  // 1. MANAGEMENT USER
                  _buildMenuCard(
                    icon: Icons.people_alt_outlined,
                    title: "Management User",
                    color: Colors.blue,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ManageUsers()),
                      );
                    },
                  ),

                  // 2. MANAGEMENT JADWAL
                  _buildMenuCard(
                    icon: Icons.calendar_month_outlined,
                    title: "Management Jadwal",
                    color: Colors.orange,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ManageSchedule(),
                        ),
                      );
                    },
                  ),

                  // 3. BUKA SESI ABSEN (BARU)
                  _buildMenuCard(
                    icon: Icons.lock_open_rounded, // Ikon gembok terbuka
                    title: "Buka Sesi Absen",
                    color: Colors.purple, // Warna Ungu biar beda
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AbsenPage()),
                      );
                    },
                  ),

                  // 4. REKAPITULASI
                  _buildMenuCard(
                    icon: Icons.analytics_outlined,
                    title: "Rekapitulasi Absensi",
                    color: Colors.green,
                    onTap: () {
                      // Navigasi ke Halaman Rekap
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RecapAbsensi()),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuCard({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.2),
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
          border: Border.all(color: color.withValues(alpha: 0.3), width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 50, color: color),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
