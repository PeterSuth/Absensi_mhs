import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ManageSchedule extends StatefulWidget {
  const ManageSchedule({super.key});

  @override
  State<ManageSchedule> createState() => _ManageScheduleState();
}

class _ManageScheduleState extends State<ManageSchedule> {
  final _jadwalController = TextEditingController();
  final _dosen2Controller = TextEditingController();
  final _dosen1Controller = TextEditingController();

  // VARIABEL BARU: KELAS
  String? _selectedKelas;
  final List<String> _listKelas = [
    'SK-A',
    'SK-B',
    'SK-C',
    'TI-A',
    'TI-B',
    'SI-A',
    'SI-B',
  ];

  // Fungsi Update/Add Jadwal
  Future<void> _showForm(String? docId, Map<String, dynamic>? data) async {
    // Reset / Isi Controller
    if (data != null) {
      _dosen1Controller.text = data['dosen_1'] ?? '';
      _jadwalController.text = data['jadwal'] ?? '';
      _dosen2Controller.text = data['dosen_2'] ?? '';
      _selectedKelas = data['kelas_tujuan']; // Ambil data kelas
    } else {
      _dosen1Controller.clear();
      _jadwalController.clear();
      _dosen2Controller.clear();
      _selectedKelas = null;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(docId == null ? "Tambah Jadwal" : "Edit Jadwal"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _dosen1Controller,
                decoration: const InputDecoration(
                  labelText: "Dosen 1",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),

              // --- DROPDOWN KELAS (BARU) ---
              DropdownButtonFormField<String>(
                initialValue: _selectedKelas,
                decoration: const InputDecoration(
                  labelText: "Untuk Kelas",
                  border: OutlineInputBorder(),
                ),
                items: _listKelas
                    .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                    .toList(),
                onChanged: (val) => _selectedKelas = val,
              ),
              // -----------------------------
              const SizedBox(height: 15),

              TextField(
                controller: _jadwalController,
                decoration: const InputDecoration(
                  labelText: "Jadwal (Hari, Jam)",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),

              TextField(
                controller: _dosen2Controller,
                decoration: const InputDecoration(
                  labelText: "Dosen 2 (Opsional)",
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("BATAL"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (docId == null) {
                // Tambah Baru
                await FirebaseFirestore.instance.collection('mata_kuliah').add({
                  'dosen_1': _dosen1Controller.text.trim(),
                  'jadwal': _jadwalController.text.trim(),
                  'dosen_2': _dosen2Controller.text.trim(),
                  'nama_mk':
                      'Mata Kuliah Baru', // Default, bisa diubah nanti atau tambah input nama MK
                  'kelas_tujuan': _selectedKelas, // Simpan Kelas
                });
              } else {
                // Update
                await FirebaseFirestore.instance
                    .collection('mata_kuliah')
                    .doc(docId)
                    .update({
                      'dosen_1': _dosen1Controller.text.trim(),
                      'jadwal': _jadwalController.text.trim(),
                      'dosen_2': _dosen2Controller.text.trim(),
                      'kelas_tujuan': _selectedKelas, // Update Kelas
                    });
              }
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
            },
            child: const Text("SIMPAN"),
          ),
        ],
      ),
    );
  }

  // Fungsi Hapus
  Future<void> _deleteMK(String docId) async {
    await FirebaseFirestore.instance
        .collection('mata_kuliah')
        .doc(docId)
        .delete();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Management Jadwal")),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showForm(null, null),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('mata_kuliah')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView.builder(
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              var data = doc.data() as Map<String, dynamic>;

              return Card(
                margin: const EdgeInsets.all(10),
                child: ListTile(
                  title: Text(data['nama_mk'] ?? 'Tanpa Nama'),
                  subtitle: Text(
                    "${data['jadwal']} • Kelas: ${data['kelas_tujuan'] ?? '-'}",
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showForm(doc.id, data),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _deleteMK(doc.id),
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
