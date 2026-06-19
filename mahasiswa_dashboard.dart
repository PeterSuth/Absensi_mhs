import 'dart:convert'; // Untuk encode Base64 & JSON
import 'dart:io'; // Untuk File
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http; // Import HTTP untuk koneksi ke Python
import 'login_screen.dart';

// [PENTING] Import Smart Camera
// Jika merah, arahkan kursor dan pilih 'Quick Fix' -> Import library
import 'package:absensi_mahasiswa/screens/smart_camera.dart';

class MahasiswaDashboard extends StatefulWidget {
  const MahasiswaDashboard({super.key});

  @override
  State<MahasiswaDashboard> createState() => _MahasiswaDashboardState();
}

class _MahasiswaDashboardState extends State<MahasiswaDashboard> {
  int _selectedIndex = 0;
  User? currentUser = FirebaseAuth.instance.currentUser;

  // --- KONFIGURASI SERVER PYTHON ---
  // PENTING:
  // 1. Jika pakai Emulator Android: Gunakan "10.0.2.2"
  // 2. Jika pakai HP Fisik (USB Debugging): Gunakan IP Laptop (contoh: "192.168.1.XX")
  // 3. Pastikan Laptop dan HP di Wifi yang sama!
  final String pythonServerIp = "10.244.131.82";

  String nama = "Loading...";
  String nim = "";
  String kelas = "";
  String email = "";

  @override
  void initState() {
    super.initState();
    _getUserData();
  }

  Future<void> _getUserData() async {
    if (currentUser != null) {
      try {
        DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser!.uid)
            .get();

        if (userDoc.exists && mounted) {
          setState(() {
            nama = userDoc['nama'] ?? "Tanpa Nama";
            nim = userDoc['nim'] ?? "-";
            kelas = userDoc['kelas'] ?? "-";
            email = userDoc['email'] ?? "-";
          });
        }
      } catch (e) {
        debugPrint("Gagal ambil data user: $e");
      }
    }
  }

  // --- LOGIKA ABSEN DENGAN AI FACE RECOGNITION ---
  Future<void> _absenHadir() async {
    // 1. [UBAH] Buka Smart Camera (Bukan ImagePicker biasa)
    // Aplikasi akan menunggu sampai user menekan tombol foto di SmartCamera
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SmartCamera()),
    );

    // 2. Cek apakah user berhasil mengambil foto?
    if (result != null && result is File) {
      if (!mounted) return;

      // Tampilkan Loading
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 15),
              Text(
                "Mencocokkan Wajah...",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );

      try {
        // 3. Convert Foto ke Base64
        File imageFile = result; // Menggunakan hasil dari SmartCamera
        List<int> imageBytes = await imageFile.readAsBytes();
        String base64Image = base64Encode(imageBytes);

        // 4. Kirim ke Server Python
        String url = "http://$pythonServerIp:5000/api/verifikasi";

        var response = await http
            .post(
              Uri.parse(url),
              headers: {"Content-Type": "application/json"},
              body: jsonEncode({"uid": currentUser!.uid, "image": base64Image}),
            )
            .timeout(const Duration(seconds: 15));

        if (!mounted) return;
        Navigator.pop(context); // Tutup Loading

        // 5. Cek Jawaban Server
        if (response.statusCode == 200) {
          var resultData = jsonDecode(response.body);

          if (resultData['status'] == 'sukses') {
            // --- WAJAH COCOK -> SIMPAN KE FIREBASE ---
            await _simpanAbsenKeFirebase();

            _showResultDialog(
              "Berhasil!",
              "Wajah Terverifikasi.\nKemiripan: ${resultData['kemiripan']}",
              true,
            );
          } else {
            // --- WAJAH TIDAK COCOK ---
            _showResultDialog("Gagal Absen", resultData['pesan'], false);
          }
        } else {
          // Error Server (500/404)
          _showResultDialog(
            "Server Error",
            "Gagal menghubungi server AI. Kode: ${response.statusCode}",
            false,
          );
        }
      } catch (e) {
        if (!mounted) return;
        Navigator.pop(context); // Tutup Loading jika error koneksi
        _showResultDialog(
          "Koneksi Gagal",
          "Pastikan Server Python aktif & IP Address benar.\nError: $e",
          false,
        );
      }
    }
  }

  // Helper: Simpan ke Firebase (Hanya dipanggil jika AI sukses)
  Future<void> _simpanAbsenKeFirebase() async {
    try {
      await FirebaseFirestore.instance.collection('absensi').add({
        'uid': currentUser!.uid,
        'nama': nama,
        'nim': nim,
        'kelas': kelas,
        'waktu': FieldValue.serverTimestamp(),
        'status': 'Hadir',
        'keterangan': 'Terverifikasi Wajah (AI)',
        'tanggal_string': DateTime.now().toString().substring(0, 10),
      });
      setState(() => _selectedIndex = 1); // Pindah ke Riwayat
    } catch (e) {
      debugPrint("Gagal simpan firebase: $e");
    }
  }

  // Helper: Dialog Hasil
  void _showResultDialog(String title, String content, bool isSuccess) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: TextStyle(color: isSuccess ? Colors.green : Colors.red),
        ),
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

  // --- FUNGSI LAIN (Ganti Pass & Logout) TETAP SAMA ---
  void _changePassword() {
    final passController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Ganti Password"),
        content: TextField(
          controller: passController,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: "Password Baru",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("BATAL"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (passController.text.length < 6) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Password minimal 6 karakter")),
                );
                return;
              }
              final navigator = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await currentUser?.updatePassword(passController.text.trim());
                navigator.pop();
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text(
                      "Password berhasil diganti! Silakan login ulang.",
                    ),
                  ),
                );
                await _logout();
              } catch (e) {
                navigator.pop();
                messenger.showSnackBar(SnackBar(content: Text("Gagal: $e")));
              }
            },
            child: const Text("SIMPAN"),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  // --- UI BUILDER ---
  Widget _buildHomeTab() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.face_retouching_natural,
            size: 80,
            color: Colors.blueAccent,
          ),
          const SizedBox(height: 20),
          Text(
            "Halo, $nama",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text("$kelas | $nim", style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 40),
          SizedBox(
            width: 220,
            height: 220,
            child: ElevatedButton(
              onPressed: _absenHadir, // Panggil fungsi Smart Camera
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[800],
                shape: const CircleBorder(),
                elevation: 10,
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.camera_front, size: 60, color: Colors.white),
                  SizedBox(height: 10),
                  Text(
                    "ABSEN\nWAJAH",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(15),
          color: Colors.blue[50],
          width: double.infinity,
          child: const Text(
            "Riwayat Kehadiran Anda",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('absensi')
                .where('uid', isEqualTo: currentUser?.uid)
                .orderBy('waktu', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(child: Text("Belum ada riwayat absen."));
              }

              return ListView.builder(
                itemCount: snapshot.data!.docs.length,
                itemBuilder: (context, index) {
                  var data =
                      snapshot.data!.docs[index].data() as Map<String, dynamic>;
                  Timestamp? t = data['waktu'] as Timestamp?;
                  DateTime date = t != null ? t.toDate() : DateTime.now();
                  return ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.green,
                      child: Icon(Icons.check, color: Colors.white),
                    ),
                    title: Text(data['status'] ?? 'Hadir'),
                    subtitle: Text(
                      "${date.day}/${date.month}/${date.year} • ${date.hour}:${date.minute}",
                    ),
                    trailing: Text(
                      data['keterangan'] ?? '-',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildProfileTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const CircleAvatar(radius: 50, child: Icon(Icons.person, size: 50)),
          const SizedBox(height: 20),
          Text(
            nama,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          Text(email, style: const TextStyle(fontSize: 14, color: Colors.grey)),
          const SizedBox(height: 30),
          ListTile(
            leading: const Icon(Icons.badge, color: Colors.blue),
            title: const Text("NIM"),
            subtitle: Text(nim),
          ),
          ListTile(
            leading: const Icon(Icons.class_, color: Colors.blue),
            title: const Text("Kelas"),
            subtitle: Text(kelas),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.lock, color: Colors.orange),
            title: const Text("Ganti Password"),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: _changePassword,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text("KELUAR AKUN"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      _buildHomeTab(),
      _buildHistoryTab(),
      _buildProfileTab(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text("Dashboard Mahasiswa"),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.blue[800],
        onTap: (index) => setState(() => _selectedIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.face), label: 'Absen'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'Riwayat'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}
