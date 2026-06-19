import 'dart:convert'; // [PENTING] Untuk mengubah kode Base64 jadi Gambar
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ManageUsers extends StatefulWidget {
  const ManageUsers({super.key});

  @override
  State<ManageUsers> createState() => _ManageUsersState();
}

class _ManageUsersState extends State<ManageUsers> {
  // Fungsi: Setujui User (Ubah status jadi approved)
  Future<void> _verifyUser(String docId) async {
    await FirebaseFirestore.instance.collection('users').doc(docId).update({
      'status': 'approved',
    });
    if (!mounted) return;
    Navigator.pop(context); // Tutup Dialog
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("User Berhasil Diverifikasi!")),
    );
  }

  // Fungsi: Hapus User
  Future<void> _deleteUser(String docId) async {
    await FirebaseFirestore.instance.collection('users').doc(docId).delete();
    if (!mounted) return;
    Navigator.pop(context); // Tutup Dialog
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("User Dihapus!")));
  }

  // Fungsi: Tampilkan Detail User (Pop Up)
  void _showDetail(Map<String, dynamic> data, String docId) {
    // Ambil data foto (String panjang)
    String fotoString = data['foto_url'] ?? '';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          "Detail Pengguna",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildInfoRow("Nama", data['nama']),
              _buildInfoRow("NIM/NIP", data['nim']),
              _buildInfoRow("Email", data['email']),
              _buildInfoRow("Role", data['role']),
              _buildInfoRow("Kelas", data['kelas'] ?? '-'), // Tampilkan Kelas

              const SizedBox(height: 10),
              Row(
                children: [
                  const Text(
                    "Status: ",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: data['status'] == 'approved'
                          ? Colors.green
                          : Colors.orange,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      (data['status'] ?? 'pending').toString().toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              const Text(
                "Foto Bukti:",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),

              // --- LOGIKA MENAMPILKAN FOTO BASE64 ---
              if (fotoString.isEmpty)
                Container(
                  height: 100,
                  width: double.infinity,
                  color: Colors.grey[200],
                  child: const Center(child: Text("Tidak ada foto")),
                )
              else
                Center(
                  child: Container(
                    height: 250, // Tinggi foto
                    width: double.infinity,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    // Decode String Base64 menjadi Gambar
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        base64Decode(fotoString),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(child: Text("Format Foto Rusak"));
                        },
                      ),
                    ),
                  ),
                ),
              // -------------------------------------
            ],
          ),
        ),
        actions: [
          // Tombol Hapus (Merah)
          TextButton(
            onPressed: () => _deleteUser(docId),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("HAPUS USER"),
          ),

          // Tombol Verifikasi (Hijau) - Hanya muncul jika status pending
          if ((data['status'] ?? 'pending') == 'pending')
            ElevatedButton(
              onPressed: () => _verifyUser(docId),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
              child: const Text("TERIMA (Verifikasi)"),
            ),

          // Tombol Tutup
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Tutup"),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text("$label: ${value ?? '-'}"),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Management User"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("Belum ada user terdaftar."));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var doc = snapshot.data!.docs[index];
              var data = doc.data() as Map<String, dynamic>;

              String nama = data['nama'] ?? 'No Name';
              String role = data['role'] ?? 'user';
              String nim = data['nim'] ?? '-';
              String status = data['status'] ?? 'pending';

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: role == 'admin'
                        ? Colors.red
                        : (role == 'dosen' ? Colors.orange : Colors.blue),
                    child: Icon(
                      role == 'admin'
                          ? Icons.admin_panel_settings
                          : (role == 'dosen' ? Icons.school : Icons.person),
                      color: Colors.white,
                    ),
                  ),
                  title: Text(
                    nama,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text("$nim • ${role.toUpperCase()}"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Badge Status
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: status == 'approved'
                              ? Colors.green[100]
                              : Colors.orange[100],
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          status == 'approved' ? 'Aktif' : 'Pending',
                          style: TextStyle(
                            color: status == 'approved'
                                ? Colors.green
                                : Colors.orange,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: () => _showDetail(data, doc.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey[200],
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: const Text("CEK"),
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
