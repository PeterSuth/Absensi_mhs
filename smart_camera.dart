import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart'; // [PENTING] Untuk WriteBuffer
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

class SmartCamera extends StatefulWidget {
  const SmartCamera({super.key});

  @override
  State<SmartCamera> createState() => _SmartCameraState();
}

class _SmartCameraState extends State<SmartCamera> {
  CameraController? _controller;
  Future<void>? _initializeControllerFuture;

  // Setup ML Kit Face Detector
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableContours: true,
      enableClassification: true,
      performanceMode: FaceDetectorMode.fast,
    ),
  );

  bool _isFaceDetected = false;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    final cameras = await availableCameras();
    // Cari kamera depan
    final frontCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _controller = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21 // Android wajib NV21 untuk ML Kit
          : ImageFormatGroup.bgra8888, // iOS wajib BGRA8888
    );

    _initializeControllerFuture = _controller!.initialize().then((_) {
      if (!mounted) return;

      // Jalankan stream gambar untuk deteksi wajah real-time
      _controller!.startImageStream((CameraImage image) {
        if (_isProcessing) return;
        _processCameraImage(image);
      });

      setState(() {});
    });
  }

  // --- FUNGSI PROSES GAMBAR (VERSI TERBARU) ---
  void _processCameraImage(CameraImage image) async {
    _isProcessing = true;
    try {
      // 1. Konversi Image Rotation
      // Kamera depan Android biasanya sensornya 270 derajat
      const InputImageRotation rotation = InputImageRotation.rotation270deg;

      // 2. Tentukan Format Gambar
      final InputImageFormat format = Platform.isAndroid
          ? InputImageFormat.nv21
          : InputImageFormat.bgra8888;

      // 3. Gabungkan Bytes dari semua Plane (WriteBuffer butuh 'flutter/foundation.dart')
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      // 4. Buat Metadata (Format BARU: InputImageMetadata)
      // Perhatikan parameter 'bytesPerRow' yang wajib di versi baru
      final metadata = InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes[0].bytesPerRow,
      );

      // 5. Buat InputImage
      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: metadata,
      );

      // 6. Deteksi Wajah
      final faces = await _faceDetector.processImage(inputImage);

      if (mounted) {
        setState(() {
          // Jika ada minimal 1 wajah terdeteksi, aktifkan tombol
          _isFaceDetected = faces.isNotEmpty;
        });
      }
    } catch (e) {
      debugPrint("Error deteksi wajah: $e");
    } finally {
      _isProcessing = false;
    }
  }

  Future<void> _takePicture() async {
    if (!_isFaceDetected || _controller == null) return;

    try {
      // Hentikan stream agar tidak crash saat capture
      await _controller!.stopImageStream();

      final image = await _controller!.takePicture();

      // Kembalikan path foto ke halaman Signup
      if (mounted) {
        Navigator.pop(context, File(image.path));
      }
    } catch (e) {
      debugPrint("Gagal ambil foto: $e");
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _faceDetector.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return Stack(
              children: [
                // 1. Tampilan Kamera Full Screen
                SizedBox(
                  width: double.infinity,
                  height: double.infinity,
                  child: CameraPreview(_controller!),
                ),

                // 2. Overlay Kotak (Pemanis UI)
                Center(
                  child: Container(
                    width: 300,
                    height: 400,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _isFaceDetected ? Colors.green : Colors.red,
                        width: 4,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),

                // 3. Pesan Status
                Positioned(
                  top: 50,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 10),
                      color: Colors.black54,
                      child: Text(
                        _isFaceDetected
                            ? "WAJAH TERDETEKSI"
                            : "ARAHKAN WAJAH KE KAMERA",
                        style: TextStyle(
                          color: _isFaceDetected ? Colors.green : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Tombol Jepret
                Positioned(
                  bottom: 30,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: FloatingActionButton.large(
                      backgroundColor:
                          _isFaceDetected ? Colors.white : Colors.grey,
                      onPressed: _isFaceDetected ? _takePicture : null,
                      child: const Icon(Icons.camera_alt, color: Colors.black),
                    ),
                  ),
                ),
              ],
            );
          } else {
            return const Center(child: CircularProgressIndicator());
          }
        },
      ),
    );
  }
}
