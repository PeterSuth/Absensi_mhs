import 'package:absensi_mahasiswa/firebase_options.dart'; // Tetap sesuai kode asli Anda
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'screens/login_screen.dart'; // Tambahan: Agar aplikasi tahu harus membuka halaman Login

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Absensi Mahasiswa', // Saya ubah judulnya agar sesuai konteks
      debugShowCheckedModeBanner:
          false, // Opsional: Menghilangkan pita 'Debug' di pojok kanan atas
      theme: ThemeData(
        // Tetap menggunakan tema warna bawaan Anda (Deep Purple)
        // Jika ingin warna biru seperti tutorial sebelumnya, ganti Colors.deepPurple jadi Colors.blue
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      // --- BAGIAN KUNCI PERUBAHAN ---
      // Sebelumnya: home: const MyHomePage(title: 'Flutter Demo Home Page'),
      // Sekarang: Kita arahkan langsung ke LoginScreen
      home: const LoginScreen(),
    );
  }
}
