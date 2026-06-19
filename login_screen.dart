import 'dosen_dashboard.dart';
import 'mahasiswa_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/role_validator.dart';
import 'signup_screen.dart';
import 'admin_dashboard.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String _selectedRole = 'mahasiswa';
  final TextEditingController _nimController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  bool _isLoading = false;

  Future<void> _login() async {
    String nim = _nimController.text.trim();
    String password = _passController.text.trim();

    if (nim.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ID dan Password wajib diisi!')),
      );
      return;
    }

    // 1. Validasi Digit
    if (!RoleValidator.validateRole(nim, _selectedRole)) {
      String msg = "";
      if (_selectedRole == 'admin') {
        msg = "ID Admin harus 16 Digit!";
      } else if (_selectedRole == 'dosen') {
        msg = "NIP Dosen harus 18 Digit!";
      } else {
        msg = "NIM Mahasiswa harus 14 Digit!";
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 2. Cari User
      QuerySnapshot query = await FirebaseFirestore.instance
          .collection('users')
          .where('nim', isEqualTo: nim)
          .limit(1)
          .get();

      if (query.docs.isEmpty) {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'ID tidak ditemukan.',
        );
      }

      var userData = query.docs.first.data() as Map<String, dynamic>;
      String email = userData['email'] ?? '';
      String status = userData['status'] ?? 'pending';
      String roleFromDb = userData['role'] ?? 'mahasiswa';
      String namaUser = userData['nama'] ?? 'User';

      // 3. Login Auth
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // 4. Cek Status (Admin auto-approved)
      if (status == 'pending') {
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        _showDialog("Akun Belum Aktif", "Menunggu verifikasi Admin.");
        return;
      }

      // 5. Cek Role
      if (roleFromDb != _selectedRole) {
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        _showDialog("Salah Role", "Akun ini terdaftar sebagai $roleFromDb.");
        return;
      }

      // 6. Login Sukses
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Halo, $namaUser!")));

      if (_selectedRole == 'admin') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const AdminDashboard()),
        );
      } else if (_selectedRole == 'dosen') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const DosenDashboard()),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const MahasiswaDashboard()),
        );
      }
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal: ${e.message}')));
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(color: Colors.red)),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("OK"),
          ),
        ],
      ),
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
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(25),
          child: Column(
            children: [
              const Icon(Icons.school, size: 80, color: Colors.blueAccent),
              const SizedBox(height: 20),
              const Text(
                "SISTEM ABSENSI",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 30),

              DropdownButtonFormField<String>(
                initialValue: _selectedRole,
                decoration: const InputDecoration(
                  labelText: "Masuk Sebagai",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
                items: ['mahasiswa', 'admin', 'dosen'].map((role) {
                  return DropdownMenuItem(
                    value: role,
                    child: Text(role.toUpperCase()),
                  );
                }).toList(),
                onChanged: (val) => setState(() => _selectedRole = val!),
              ),
              const SizedBox(height: 15),

              TextField(
                controller: _nimController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: labelId, // Label berubah dinamis
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.badge),
                ),
              ),
              const SizedBox(height: 15),

              TextField(
                controller: _passController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: "Password",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SignupScreen()),
                    ),
                    child: const Text("Daftar Akun Baru"),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[800],
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text("MASUK"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
