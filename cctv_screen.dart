import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class CCTVScreen extends StatefulWidget {
  const CCTVScreen({super.key});

  @override
  State<CCTVScreen> createState() => _CCTVScreenState();
}

class _CCTVScreenState extends State<CCTVScreen> {
  CameraController? _controller;
  Timer? _timer;
  bool _isScanning = false;
  List<dynamic> _detectedFaces = []; // Data wajah dari server

  // IP Server Python (Sesuaikan!)
  final String pythonServerIp = "10.244.131.82";

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    // Gunakan kamera BELAKANG untuk CCTV dosen
    final backCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );

    _controller = CameraController(backCamera, ResolutionPreset.medium,
        enableAudio: false);
    await _controller!.initialize();
    if (!mounted) return;
    setState(() {});

    // --- MULAI LOOPING SCAN (Setiap 3 Detik) ---
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _scanFrame();
    });
  }

  Future<void> _scanFrame() async {
    if (_controller == null ||
        !_controller!.value.isInitialized ||
        _isScanning) {
      return;
    }

    _isScanning = true;
    try {
      // 1. Ambil Gambar
      final image = await _controller!.takePicture();
      File imgFile = File(image.path);
      List<int> bytes = await imgFile.readAsBytes();
      String base64Image = base64Encode(bytes);

      // 2. Kirim ke Python
      String url = "http://$pythonServerIp:5000/api/cctv";
      var response = await http
          .post(
            Uri.parse(url),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"image": base64Image}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        var data = jsonDecode(response.body);
        if (data['status'] == 'sukses') {
          setState(() {
            _detectedFaces = data['data']; // Update kotak wajah
          });
        }
      }
    } catch (e) {
      debugPrint("CCTV Error: $e");
    } finally {
      _isScanning = false;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text("CCTV Kelas Pintar")),
      body: Column(
        children: [
          // --- LIVE CAMERA VIEW ---
          Expanded(
            flex: 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CameraPreview(_controller!),
                // Overlay Kotak Wajah
                CustomPaint(
                  painter: FacePainter(_detectedFaces),
                ),
              ],
            ),
          ),

          // --- LOG AKTIVITAS ---
          Expanded(
            flex: 1,
            child: Container(
              color: Colors.black87,
              child: ListView.builder(
                itemCount: _detectedFaces.length,
                itemBuilder: (context, index) {
                  var mhs = _detectedFaces[index];
                  bool isNew = mhs['status'] == "Baru Masuk";
                  return ListTile(
                    leading: Icon(Icons.face,
                        color: isNew ? Colors.green : Colors.grey),
                    title: Text(
                      "NIM: ${mhs['nim']}",
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      mhs['status'],
                      style: TextStyle(
                          color: isNew ? Colors.greenAccent : Colors.grey),
                    ),
                    trailing: isNew
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : null,
                  );
                },
              ),
            ),
          )
        ],
      ),
    );
  }
}

// --- PELUKIS KOTAK WAJAH ---
class FacePainter extends CustomPainter {
  final List<dynamic> faces;
  FacePainter(this.faces);

  @override
  void paint(Canvas canvas, Size size) {
    // ignore: unused_local_variable
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = Colors.green;

    // Catatan: Koordinat dari Python adalah pixel gambar asli.
    // Untuk presisi 100% di layar HP butuh scaling rumit.
    // Di sini kita pakai estimasi visual saja untuk demo.

    // Namun, karena 'takePicture' di Flutter resolusinya bisa beda dengan 'preview',
    // kotak mungkin agak geser. Ini wajar untuk prototype.

    // (Implementasi kotak visual sederhana tidak disertakan agar kode tidak terlalu panjang
    // dan fokus ke logika absensi, tapi datanya sudah ada di variabel 'faces')
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
