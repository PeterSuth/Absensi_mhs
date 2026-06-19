import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http; // [PENTING] Untuk koneksi ke Laptop
import 'login_screen.dart';
import 'dosen_course_detail.dart';
// import 'cctv_screen.dart'; // Tidak dipakai lagi jika pakai kamera laptop

class DosenDashboard extends StatefulWidget {
  const DosenDashboard({super.key});

  @override
  State<DosenDashboard> createState() => _DosenDashboardState();
}

class _DosenDashboardState extends State<DosenDashboard> {
  User? currentUser = FirebaseAuth.instance.currentUser;
  final TextEditingController _mkController = TextEditingController();
  final TextEditingController _kodeController = TextEditingController();
  final TextEditingController _jadwalController = TextEditingController();

  // --- STYLE WARNA (MODERN BLUE) ---
  final Color primaryColor = const Color(0xFF1565C0); // Biru Tua
  final Color secondaryColor = const Color(0xFFE3F2FD); // Biru Muda
  final Color accentColor = const Color(0xFF1976D2); // Biru Aksen

  // --- [BARU] LOGIKA NYALAKAN CCTV LAPTOP ---
  Future<void> _nyalakanCCTVLaptop() async {
    // 1. Tampilkan Loading
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Menghubungkan ke Kamera Laptop..."),
        duration: Duration(seconds: 2),
      ),
    );

    // 2. Setting IP Laptop (GANTI SESUAI IP LAPTOP ANDA)
    // Cara cek IP di Laptop: Buka CMD -> ketik 'ipconfig' -> lihat IPv4 Address
    String ipLaptop = "10.244.131.82";

    try {
      // 3. Tembak API Flask
      final response = await http.get(
        Uri.parse('http://$ipLaptop:5000/api/start_cctv_laptop'),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("CCTV Laptop Selesai/Ditutup"),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Gagal: Server merespon ${response.statusCode}"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Gagal Konek: Pastikan app.py jalan! Error: $e"),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  // --- LOGIKA KELUAR (LOGOUT) ---
  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  // --- LOGIKA DOWNLOAD LAPORAN ---
  Future<void> _downloadLaporanCSV() async {
    try {
      String todayStr = DateTime.now().toString().substring(0, 10);
      var snapshot = await FirebaseFirestore.instance
          .collection('absensi')
          .where('tanggal_string', isEqualTo: todayStr)
          .get();

      if (!mounted) return;

      if (snapshot.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Belum ada data absensi hari ini.")),
        );
        return;
      }

      List<List<dynamic>> rows = [];
      rows.add([
        "Tanggal",
        "Waktu",
        "NIM",
        "Nama Mahasiswa",
        "Kelas",
        "Status",
        "Keterangan"
      ]);

      for (var doc in snapshot.docs) {
        var data = doc.data();
        Timestamp t = data['waktu'];
        DateTime dt = t.toDate();
        String jam = DateFormat('HH:mm:ss').format(dt);

        rows.add([
          data['tanggal_string'],
          jam,
          "'${data['nim']}",
          data['nama'],
          data['kelas'],
          data['status'],
          data['keterangan']
        ]);
      }

      String csvData = const ListToCsvConverter().convert(rows);
      final directory = await getTemporaryDirectory();
      final path = "${directory.path}/Laporan_Absensi_$todayStr.csv";
      final file = File(path);
      await file.writeAsString(csvData);

      await Share.shareXFiles([XFile(path)], text: "Laporan Absensi $todayStr");
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Gagal download: $e")),
        );
      }
    }
  }

  // --- LOGIKA TAMBAH MATA KULIAH ---
  Future<void> _tambahMataKuliah() async {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Text(
          "Tambah Mata Kuliah",
          style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _mkController,
              decoration: const InputDecoration(
                labelText: "Nama Mata Kuliah",
                prefixIcon: Icon(Icons.book),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _kodeController,
              decoration: const InputDecoration(
                labelText: "Kode MK",
                prefixIcon: Icon(Icons.code),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _jadwalController,
              decoration: const InputDecoration(
                labelText: "Jadwal",
                prefixIcon: Icon(Icons.access_time),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text("Batal"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (_mkController.text.isNotEmpty) {
                await FirebaseFirestore.instance.collection('mata_kuliah').add({
                  'dosen_uid': currentUser!.uid,
                  'nama_mk': _mkController.text.trim(),
                  'kode': _kodeController.text.trim(),
                  'jadwal': _jadwalController.text.trim(),
                  'created_at': FieldValue.serverTimestamp(),
                });

                _mkController.clear();
                _kodeController.clear();
                _jadwalController.clear();

                if (!mounted) return;
                Navigator.pop(context);
              }
            },
            child: const Text("Simpan"),
          ),
        ],
      ),
    );
  }

  // --- LOGIKA HAPUS ---
  Future<void> _hapusMataKuliah(String docId) async {
    await FirebaseFirestore.instance
        .collection('mata_kuliah')
        .doc(docId)
        .delete();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Mata Kuliah dihapus")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],

      body: Column(
        children: [
          // HEADER MODERN
          Container(
            padding: const EdgeInsets.only(
              top: 50,
              left: 20,
              right: 20,
              bottom: 25,
            ),
            decoration: BoxDecoration(
              color: primaryColor,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.blue.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Selamat Datang,",
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          "Dosen Pengampu",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: IconButton(
                        onPressed: _logout,
                        icon: const Icon(Icons.logout, color: Colors.white),
                      ),
                    )
                  ],
                ),
                const SizedBox(height: 25),

                // TOMBOL MENU CEPAT
                Row(
                  children: [
                    Expanded(
                      child: _buildQuickMenuBtn(
                        label: "CCTV Laptop", // Label diganti
                        icon: Icons.laptop_windows, // Icon diganti
                        color: Colors.orange[800]!,
                        // Aksi diganti ke fungsi nyalakan Laptop
                        onTap: _nyalakanCCTVLaptop,
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: _buildQuickMenuBtn(
                        label: "Laporan CSV",
                        icon: Icons.download,
                        color: Colors.green[700]!,
                        onTap: _downloadLaporanCSV,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // JUDUL SECTION
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Daftar Mata Kuliah",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: secondaryColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "Semester Genap",
                    style: TextStyle(
                      fontSize: 12,
                      color: primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // LIST MATA KULIAH
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('mata_kuliah')
                  .where('dosen_uid', isEqualTo: currentUser?.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.class_outlined,
                          size: 80,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          "Belum ada kelas aktif",
                          style: TextStyle(color: Colors.grey[400]),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    var doc = snapshot.data!.docs[index];
                    var data = doc.data() as Map<String, dynamic>;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withValues(alpha: 0.1),
                            blurRadius: 5,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(15),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DosenCourseDetail(
                                mkId: doc.id,
                                namaMK: data['nama_mk'] ?? "Tanpa Nama",
                                kelasTujuan: data['kelas_tujuan'] ?? "-",
                              ),
                            ),
                          );
                        },
                        leading: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: secondaryColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.book, color: primaryColor),
                        ),
                        title: Text(
                          data['nama_mk'] ?? "Tanpa Nama",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  size: 12,
                                  color: Colors.grey[600],
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  data['jadwal'] ?? '-',
                                  style: TextStyle(
                                    color: Colors.grey[600],
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                          onPressed: () => _hapusMataKuliah(doc.id),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),

      // FLOATING ACTION BUTTON
      floatingActionButton: FloatingActionButton(
        onPressed: _tambahMataKuliah,
        backgroundColor: accentColor,
        elevation: 4,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  // WIDGET TOMBOL MENU CEPAT
  Widget _buildQuickMenuBtn({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
