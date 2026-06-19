import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart'; // Pastikan sudah install intl di pubspec.yaml
import 'dart:math';

class AbsenPage extends StatefulWidget {
  const AbsenPage({super.key});

  @override
  State<AbsenPage> createState() => _AbsenPageState();
}

class _AbsenPageState extends State<AbsenPage> {
  // Fungsi untuk Membuat Kode Unik (Token Absen)
  String _generateRandomCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    Random rnd = Random();
    return String.fromCharCodes(
      Iterable.generate(5, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
    );
  }

  // Fungsi: Buka Sesi Absen
  Future<void> _bukaAbsen(Map<String, dynamic> mkData, String mkId) async {
    // 1. Buat Kode Unik
    String kodeUnik = _generateRandomCode();
    String tanggalHariIni = DateFormat('yyyy-MM-dd').format(DateTime.now());

    // 2. Simpan Sesi ke Firestore (Collection 'sessions')
    // Kita simpan di collection baru bernama 'absensi_sessions'
    await FirebaseFirestore.instance.collection('absensi_sessions').add({
      'mk_id': mkId,
      'nama_mk': mkData['nama_mk'],
      'dosen_1': mkData['dosen_1'],
      'dosen_2': mkData['dosen_2'],
      'jadwal': mkData['jadwal'],
      'tanggal': tanggalHariIni,
      'waktu_buka': Timestamp.now(),
      'kode_unik': kodeUnik,
      'status': 'open', // Status open artinya mahasiswa bisa absen
    });

    if (!mounted) return;

    // 3. Tampilkan Kode ke Dosen
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Sesi Absen Dibuka!"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Silakan bagikan kode ini ke mahasiswa:"),
            const SizedBox(height: 20),
            Text(
              kodeUnik,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                letterSpacing: 5,
                color: Colors.blueAccent,
              ),
            ),
            const SizedBox(height: 10),
            const Text("Status: OPEN", style: TextStyle(color: Colors.green)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("TUTUP"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Buka Sesi Absen"),
        centerTitle: true,
        backgroundColor: Colors.blueAccent,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('mata_kuliah')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("Belum ada mata kuliah."));
          }

          var docs = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var data = docs[index].data() as Map<String, dynamic>;
              var docId = docs[index].id;

              return Card(
                elevation: 4,
                margin: const EdgeInsets.only(bottom: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['nama_mk'] ?? '-',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 16,
                            color: Colors.grey,
                          ),
                          const SizedBox(width: 5),
                          Text(data['jadwal'] ?? '-'),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text("Dosen: ${data['dosen_1'] ?? '-'}"),
                      const SizedBox(height: 15),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _bukaAbsen(data, docId),
                          icon: const Icon(Icons.lock_open),
                          label: const Text("BUKA ABSEN"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
