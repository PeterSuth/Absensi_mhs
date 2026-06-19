import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class DosenCourseDetail extends StatefulWidget {
  final String mkId;
  final String namaMK;
  final String kelasTujuan;

  const DosenCourseDetail({
    super.key,
    required this.mkId,
    required this.namaMK,
    required this.kelasTujuan,
  });

  @override
  State<DosenCourseDetail> createState() => _DosenCourseDetailState();
}

class _DosenCourseDetailState extends State<DosenCourseDetail> {
  String todayDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
  bool _isGeneratingPdf = false;

  // Fungsi Update Status (Manual)
  Future<void> _updateStatus(
    String uid,
    String namaMhs,
    String nimMhs,
    String newStatus,
  ) async {
    try {
      var query = await FirebaseFirestore.instance
          .collection('absensi')
          .where('uid', isEqualTo: uid)
          .where('mk_id', isEqualTo: widget.mkId)
          .where('tanggal_string', isEqualTo: todayDate)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        await query.docs.first.reference.update({
          'status': newStatus,
          'keterangan': 'Diedit Dosen',
        });
      } else {
        await FirebaseFirestore.instance.collection('absensi').add({
          'uid': uid,
          'nama': namaMhs,
          'nim': nimMhs,
          'kelas': widget.kelasTujuan,
          'mk_id': widget.mkId,
          'nama_mk': widget.namaMK,
          'status': newStatus,
          'keterangan': 'Input Manual Dosen',
          'waktu': FieldValue.serverTimestamp(),
          'tanggal_string': todayDate,
        });
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Status $namaMhs diubah jadi $newStatus")),
      );
      setState(() {});
    } catch (e) {
      debugPrint("Error update status: $e");
    }
  }

  // --- FUNGSI CETAK PDF (BARU) ---
  Future<void> _printPdf() async {
    setState(() => _isGeneratingPdf = true);

    try {
      final doc = pw.Document();

      // 1. Ambil Data Mahasiswa di Kelas Ini
      var mhsSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'mahasiswa')
          .where('kelas', isEqualTo: widget.kelasTujuan)
          .get();

      List<List<String>> dataLaporan = [];

      // 2. Loop setiap mahasiswa untuk cek status absennya
      for (var docMhs in mhsSnapshot.docs) {
        var mhsData = docMhs.data();
        String uid = docMhs.id;
        String nama = mhsData['nama'] ?? '-';
        String nim = mhsData['nim'] ?? '-';

        // Cek Absen Hari Ini
        var absenSnapshot = await FirebaseFirestore.instance
            .collection('absensi')
            .where('uid', isEqualTo: uid)
            .where('tanggal_string', isEqualTo: todayDate)
            .limit(1)
            .get();

        String status = "Alpha"; // Default
        String jam = "-";

        if (absenSnapshot.docs.isNotEmpty) {
          var absenData = absenSnapshot.docs.first.data();
          status = absenData['status'] ?? "Alpha";
          Timestamp? t = absenData['waktu'] as Timestamp?;
          if (t != null) {
            jam = DateFormat('HH:mm').format(t.toDate());
          }
        }

        // Masukkan ke list untuk PDF
        dataLaporan.add([nim, nama, jam, status]);
      }

      // 3. Buat Halaman PDF
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Header(
                  level: 0,
                  child: pw.Text(
                    "LAPORAN HARIAN KELAS",
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Text("Mata Kuliah : ${widget.namaMK}"),
                pw.Text("Kelas       : ${widget.kelasTujuan}"),
                pw.Text("Tanggal     : $todayDate"),
                pw.Divider(),
                pw.SizedBox(height: 10),

                pw.TableHelper.fromTextArray(
                  context: context,
                  headers: ['NIM', 'Nama Mahasiswa', 'Jam Masuk', 'Status'],
                  data: dataLaporan,
                  headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                  headerDecoration: const pw.BoxDecoration(
                    color: PdfColors.blue800,
                  ),
                  rowDecoration: const pw.BoxDecoration(
                    border: pw.Border(
                      bottom: pw.BorderSide(color: PdfColors.grey300),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );

      // 4. Tampilkan Preview
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => doc.save(),
      );
    } catch (e) {
      debugPrint("Gagal print: $e");
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Gagal mencetak: $e")));
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.namaMK, style: const TextStyle(fontSize: 16)),
            Text(
              "${widget.kelasTujuan} • $todayDate",
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        actions: [
          // TOMBOL PRINT
          IconButton(
            onPressed: _isGeneratingPdf ? null : _printPdf,
            icon: _isGeneratingPdf
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.print),
            tooltip: "Cetak Laporan Hari Ini",
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'mahasiswa')
            .where('kelas', isEqualTo: widget.kelasTujuan)
            .snapshots(),
        builder: (context, snapshotMhs) {
          if (snapshotMhs.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshotMhs.hasData || snapshotMhs.data!.docs.isEmpty) {
            return const Center(
              child: Text("Tidak ada mahasiswa di kelas ini."),
            );
          }

          var students = snapshotMhs.data!.docs;

          return ListView.builder(
            itemCount: students.length,
            itemBuilder: (context, index) {
              var mhsData = students[index].data() as Map<String, dynamic>;
              String uid = students[index].id;
              String nama = mhsData['nama'] ?? 'No Name';
              String nim = mhsData['nim'] ?? '-';

              return FutureBuilder<QuerySnapshot>(
                future: FirebaseFirestore.instance
                    .collection('absensi')
                    .where('uid', isEqualTo: uid)
                    .where('tanggal_string', isEqualTo: todayDate)
                    .limit(1)
                    .get(),
                builder: (context, snapshotAbsen) {
                  String currentStatus = "Alpha";

                  if (snapshotAbsen.hasData &&
                      snapshotAbsen.data!.docs.isNotEmpty) {
                    var absenData =
                        snapshotAbsen.data!.docs.first.data()
                            as Map<String, dynamic>;
                    currentStatus = absenData['status'] ?? "Hadir";
                  }

                  Color statusColor = Colors.red;
                  if (currentStatus == 'Hadir') {
                    statusColor = Colors.green;
                  } else if (currentStatus == 'Sakit') {
                    statusColor = Colors.orange;
                  } else if (currentStatus == 'Izin') {
                    statusColor = Colors.blue;
                  }
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Colors.grey[200],
                            child: Text(
                              nama.isNotEmpty ? nama[0] : '?',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 15),

                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  nama,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  nim,
                                  style: const TextStyle(color: Colors.grey),
                                ),
                              ],
                            ),
                          ),

                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: statusColor),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value:
                                    [
                                      'Hadir',
                                      'Sakit',
                                      'Izin',
                                      'Alpha',
                                    ].contains(currentStatus)
                                    ? currentStatus
                                    : 'Alpha',
                                items: ['Hadir', 'Sakit', 'Izin', 'Alpha'].map((
                                  String val,
                                ) {
                                  return DropdownMenuItem(
                                    value: val,
                                    child: Text(
                                      val,
                                      style: TextStyle(
                                        color: val == 'Hadir'
                                            ? Colors.green
                                            : val == 'Alpha'
                                            ? Colors.red
                                            : Colors.orange[800],
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (newVal) {
                                  if (newVal != null &&
                                      newVal != currentStatus) {
                                    _updateStatus(uid, nama, nim, newVal);
                                  }
                                },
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
          );
        },
      ),
    );
  }
}
