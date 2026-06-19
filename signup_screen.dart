import 'dart:convert'; // [PENTING] Wajib ada untuk Base64
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/role_validator.dart';
// Pastikan import ini benar (sesuai nama project Anda)
import 'package:absensi_mahasiswa/screens/smart_camera.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _namaController = TextEditingController();
  final _nimController = TextEditingController();

  String _selectedRole = 'mahasiswa';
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

  // --- MODIFIKASI: Menggunakan 3 Variabel Foto ---
  File? _imgDepan;
  File? _imgKiri;
  File? _imgKanan;

  bool _isLoading = false;

  // Fungsi membuka Smart Camera dengan parameter posisi
  Future<void> _pickImage(String posisi) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SmartCamera()),
    );

    if (result != null && result is File) {
      setState(() {
        if (posisi == 'depan') _imgDepan = result;
        if (posisi == 'kiri') _imgKiri = result;
        if (posisi == 'kanan') _imgKanan = result;
      });
    }
  }

  Future<void> _register() async {
    // 1. Validasi Input (Cek 3 Foto sekaligus)
    if (_namaController.text.isEmpty ||
        _nimController.text.isEmpty ||
        _emailController.text.isEmpty ||
        _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Semua data teks wajib diisi!")),
      );
      return;
    }

    // Validasi Foto Terpisah agar pesan jelas
    if (_imgDepan == null || _imgKiri == null || _imgKanan == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Wajib ambil 3 Foto (Depan, Kiri, Kanan)!")),
      );
      return;
    }

    if (_selectedRole == 'mahasiswa' && _selectedKelas == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Mahasiswa wajib memilih Kelas!")),
      );
      return;
    }

    String idNomor = _nimController.text.trim();
    // Validasi NIM tetap SESUAI PERMINTAAN (Tidak dirubah)
    if (!RoleValidator.validateRole(idNomor, _selectedRole)) {
      String msg = "";
      if (_selectedRole == 'admin') {
        msg = "ID Admin wajib 16 Digit!";
      } else if (_selectedRole == 'dosen') {
        msg = "NIP Dosen wajib 18 Digit!";
      } else {
        msg = "NIM Mahasiswa wajib 14 Digit!";
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 2. Buat Akun Auth
      UserCredential userCredential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      String uid = userCredential.user!.uid;

      // 3. PROSES 3 FOTO MENJADI BASE64 LIST
      List<String> fotoSamples = [];

      // Helper convert
      Future<String> fileToBase64(File f) async {
        List<int> bytes = await f.readAsBytes();
        return base64Encode(bytes);
      }

      fotoSamples.add(await fileToBase64(_imgDepan!));
      fotoSamples.add(await fileToBase64(_imgKiri!));
      fotoSamples.add(await fileToBase64(_imgKanan!));

      // 4. Siapkan Data
      String statusAwal = (_selectedRole == 'admin') ? 'approved' : 'pending';
      String kelasSimpan =
          (_selectedRole == 'mahasiswa') ? _selectedKelas! : '-';

      // 5. Simpan ke Firestore
      // Kita simpan sebagai 'foto_samples' (List) agar Server Python DeepFace bisa baca 3 foto
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'nama': _namaController.text.trim(),
        'nim': idNomor,
        'kelas': kelasSimpan,
        'email': _emailController.text.trim(),
        'role': _selectedRole,
        'status': statusAwal,
        'foto_samples': fotoSamples, // <--- LIST 3 FOTO
        'foto_url':
            fotoSamples[0], // Backup (Foto Depan) untuk tampilan UI Dashboard
        'created_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      String successMsg = (_selectedRole == 'admin')
          ? "Admin Berhasil Terdaftar! Silakan Login."
          : "Registrasi Berhasil! Tunggu verifikasi Admin.";

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMsg), backgroundColor: Colors.green),
      );
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Gagal: ${e.message}")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Widget Pembantu untuk Tampilan Foto Kecil
  Widget _buildPhotoCircle(String label, File? file, String posisi) {
    return Column(
      children: [
        GestureDetector(
          onTap: () => _pickImage(posisi),
          child: CircleAvatar(
            radius: 35, // Ukuran sedikit lebih kecil agar muat 3 berjejer
            backgroundColor:
                file != null ? Colors.green[100] : Colors.grey[300],
            backgroundImage: file != null ? FileImage(file) : null,
            child: file == null
                ? const Icon(Icons.camera_alt, color: Colors.grey)
                : null,
          ),
        ),
        const SizedBox(height: 5),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    String labelId = "NIM (14 Digit)";
    if (_selectedRole == 'admin') {
      labelId = "ID Admin (16 Digit)";
    } else if (_selectedRole == 'dosen') {
      labelId = "NIP (18 Digit)";
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Daftar Akun Baru")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // --- BAGIAN FOTO (MODIFIKASI: 3 Posisi) ---
            const Text("Ambil 3 Sisi Wajah",
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildPhotoCircle("Serong Kiri", _imgKiri, 'kiri'),
                _buildPhotoCircle("Depan", _imgDepan, 'depan'),
                _buildPhotoCircle("Serong Kanan", _imgKanan, 'kanan'),
              ],
            ),
            const SizedBox(height: 25),

            // --- MULAI DARI SINI KE BAWAH ADALAH KODE ASLI ANDA (TIDAK DIRUBAH) ---

            // Dropdown ROLE
            DropdownButtonFormField<String>(
              initialValue: _selectedRole,
              decoration: const InputDecoration(
                labelText: "Daftar Sebagai",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
              items: ['mahasiswa', 'dosen', 'admin'].map((role) {
                return DropdownMenuItem(
                  value: role,
                  child: Text(role.toUpperCase()),
                );
              }).toList(),
              onChanged: (val) {
                setState(() {
                  _selectedRole = val!;
                  if (_selectedRole != 'mahasiswa') _selectedKelas = null;
                });
              },
            ),
            const SizedBox(height: 15),

            TextField(
              controller: _namaController,
              decoration: const InputDecoration(
                labelText: "Nama Lengkap",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),

            TextField(
              controller: _nimController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: labelId,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.badge),
              ),
            ),
            const SizedBox(height: 15),

            if (_selectedRole == 'mahasiswa') ...[
              DropdownButtonFormField<String>(
                initialValue: _selectedKelas,
                decoration: const InputDecoration(
                  labelText: "Pilih Kelas",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.class_),
                ),
                items: _listKelas.map((kelas) {
                  return DropdownMenuItem(value: kelas, child: Text(kelas));
                }).toList(),
                onChanged: (val) => setState(() => _selectedKelas = val),
              ),
              const SizedBox(height: 15),
            ],

            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: "Email",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),

            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: "Password",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 30),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _register,
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text("DAFTAR SEKARANG"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
