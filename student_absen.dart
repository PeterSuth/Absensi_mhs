import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class StudentAbsen extends StatefulWidget {
  const StudentAbsen({super.key});

  @override
  State<StudentAbsen> createState() => _StudentAbsenState();
}

class _StudentAbsenState extends State<StudentAbsen> {
  final _kodeController = TextEditingController();
  final _namaController =
      TextEditingController(); // Input nama manual biar mudah
  bool _isLoading = false;

  // Fungsi Proses Absen
  Future<void> _submitAbsen() async {
    String kodeInput = _kodeController.text.trim();
    String namaMhs = _namaController.text.trim();

    if (kodeInput.isEmpty || namaMhs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Kode dan Nama harus diisi!")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Cari Sesi Absen berdasarkan Kode Unik
      var sessionQuery = await FirebaseFirestore.instance
          .collection('absensi_sessions')
          .where('kode_unik', isEqualTo: kodeInput)
          .where('status', isEqualTo: 'open') // Hanya bisa absen jika sesi OPEN
          .limit(1)
          .get();

      if (sessionQuery.docs.isEmpty) {
        throw "Kode salah atau sesi absen sudah ditutup.";
      }

      var sessionDoc = sessionQuery.docs.first;
      var sessionData = sessionDoc.data();
      String sessionId = sessionDoc.id;
      String currentUid = FirebaseAuth.instance.currentUser?.uid ?? 'guest';

      // 2. Cek apakah mahasiswa ini SUDAH absen sebelumnya di sesi ini?
      // (Optional: mencegah absen ganda)
      var checkExisting = await FirebaseFirestore.instance
          .collection('absensi_records')
          .where('session_id', isEqualTo: sessionId)
          .where(
            'nama_mahasiswa',
            isEqualTo: namaMhs,
          ) // Cek via nama (sederhana)
          .limit(1)
          .get();

      if (checkExisting.docs.isNotEmpty) {
        throw "Kamu sudah melakukan absen di sesi ini!";
      }

      // 3. Simpan Data Absensi ke Collection 'absensi_records'
      await FirebaseFirestore.instance.collection('absensi_records').add({
        'session_id': sessionId,
        'mk_id': sessionData['mk_id'],
        'nama_mk': sessionData['nama_mk'],
        'nama_mahasiswa': namaMhs,
        'student_uid': currentUid,
        'waktu_absen': Timestamp.now(),
        'tanggal': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      });

      if (!mounted) return;

      // 4. Tampilkan Sukses & Kembali
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text("Berhasil!"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 60),
              const SizedBox(height: 10),
              Text(
                "Absensi tercatat untuk mata kuliah:\n${sessionData['nama_mk']}",
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx); // Tutup dialog
                Navigator.pop(context); // Kembali ke dashboard
              },
              child: const Text("OK"),
            ),
          ],
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Gagal: ${e.toString()}")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Input Kode Absen")),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              "Masukkan Kode Unik dari Dosen",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _namaController,
              decoration: const InputDecoration(
                labelText: "Nama Mahasiswa",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _kodeController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: "Kode Unik (5 Digit)",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.vpn_key),
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submitAbsen,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  foregroundColor: Colors.white,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        "ABSEN SEKARANG",
                        style: TextStyle(fontSize: 18),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
