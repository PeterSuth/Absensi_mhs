import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class RecapAbsensi extends StatefulWidget {
  const RecapAbsensi({super.key});

  @override
  State<RecapAbsensi> createState() => _RecapAbsensiState();
}

class _RecapAbsensiState extends State<RecapAbsensi> {
  // --- VARIABEL FILTER ---
  String? _selectedMK;
  String? _selectedKelas;
  String _selectedPeriode = 'Desember 2025'; // Default

  // List Data Dummy
  final List<String> _listKelas = [
    'SK-A',
    'SK-B',
    'SK-C',
    'TI-A',
    'TI-B',
    'SI-A',
    'SI-B',
  ];
  final List<String> _listPeriode = [
    'November 2025',
    'Desember 2025',
    'Januari 2026',
  ];

  List<Map<String, dynamic>> _filteredData = [];
  bool _isLoading = false;
  bool _isDataLoaded = false;

  // --- FUNGSI 1: AMBIL DATA (FILTER) ---
  Future<void> _fetchData() async {
    if (_selectedKelas == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Mohon pilih KELAS terlebih dahulu.")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Ambil data dari Firebase
      QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('absensi')
          .orderBy('waktu', descending: true)
          .get();

      List<Map<String, dynamic>> tempResults = [];

      for (var doc in snapshot.docs) {
        var data = doc.data() as Map<String, dynamic>;

        // LOGIKA FILTER
        String kelasMhs = data['kelas'] ?? '';
        if (kelasMhs != _selectedKelas) continue;

        // (Opsional: Filter Mata Kuliah / Periode di sini jika data sudah lengkap)

        tempResults.add(data);
      }

      if (!mounted) return;

      setState(() {
        _filteredData = tempResults;
        _isDataLoaded = true;
      });

      if (tempResults.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Data tidak ditemukan untuk filter ini."),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- FUNGSI 2: CETAK PDF ---
  Future<void> _printPdf() async {
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Header(
                level: 0,
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      "LAPORAN ABSENSI",
                      style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      "Periode: $_selectedPeriode",
                      style: const pw.TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                "Mata Kuliah : ${_selectedMK ?? '-'}",
                style: const pw.TextStyle(fontSize: 14),
              ),
              pw.Text(
                "Kelas       : $_selectedKelas",
                style: const pw.TextStyle(fontSize: 14),
              ),
              pw.Divider(),
              pw.SizedBox(height: 10),

              pw.TableHelper.fromTextArray(
                context: context,
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.blue800,
                ),
                headers: <String>[
                  'Tanggal',
                  'Nama Mahasiswa',
                  'NIM',
                  'Status',
                  'Ket',
                ],
                data: _filteredData.map((data) {
                  Timestamp? t = data['waktu'] as Timestamp?;
                  String tgl = t != null
                      ? DateFormat('dd/MM/yyyy HH:mm').format(t.toDate())
                      : '-';
                  return [
                    tgl,
                    data['nama'] ?? '-',
                    data['nim'] ?? '-',
                    data['status'] ?? 'Hadir',
                    data['keterangan'] ?? '-',
                  ];
                }).toList(),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "REKAPITULASI ABSENSI",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: Colors.blue[800], // Warna Biru Admin
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: Colors.grey[50], // Background agak abu terang (clean)
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- DROPDOWN FILTER ---
            _buildLabel("MATA KULIAH"),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('mata_kuliah')
                  .snapshots(),
              builder: (context, snapshot) {
                List<DropdownMenuItem<String>> mkItems = [];
                if (snapshot.hasData) {
                  mkItems = snapshot.data!.docs.map((doc) {
                    var data = doc.data() as Map<String, dynamic>;
                    return DropdownMenuItem(
                      value: data['nama_mk'].toString(),
                      child: Text(data['nama_mk'].toString().toUpperCase()),
                    );
                  }).toList();
                }
                return _buildDropdown(
                  hint: "Pilih Mata Kuliah",
                  value: _selectedMK,
                  items: mkItems,
                  onChanged: (val) => setState(() => _selectedMK = val),
                );
              },
            ),

            const SizedBox(height: 15),

            _buildLabel("KELAS"),
            _buildDropdown(
              hint: "Pilih Kelas",
              value: _selectedKelas,
              items: _listKelas
                  .map((k) => DropdownMenuItem(value: k, child: Text(k)))
                  .toList(),
              onChanged: (val) => setState(() => _selectedKelas = val),
            ),

            const SizedBox(height: 15),

            _buildLabel("PERIODE"),
            _buildDropdown(
              hint: "Pilih Periode",
              value: _selectedPeriode,
              items: _listPeriode
                  .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                  .toList(),
              onChanged: (val) => setState(() => _selectedPeriode = val!),
            ),

            const SizedBox(height: 30),

            // --- TOMBOL ACTION ---
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[300], // Warna Cancel soft
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      "BATAL",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _fetchData,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[800], // Warna Confirm Biru
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            "TAMPILKAN DATA",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 30),
            const Divider(),
            const SizedBox(height: 10),

            // --- HASIL TABEL ---
            if (_isDataLoaded && _filteredData.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Hasil Laporan:",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  ElevatedButton.icon(
                    onPressed: _printPdf,
                    icon: const Icon(Icons.picture_as_pdf, size: 18),
                    label: const Text("Export PDF"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red[700],
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Tabel Hasil
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(
                      Colors.blue[50],
                    ), // Header Biru Muda
                    columns: const [
                      DataColumn(
                        label: Text(
                          "Waktu",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          "Nama",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          "NIM",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          "Kelas",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          "Status",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                    rows: _filteredData.map((data) {
                      Timestamp? t = data['waktu'] as Timestamp?;
                      String time = t != null
                          ? DateFormat('dd/MM HH:mm').format(t.toDate())
                          : '-';
                      return DataRow(
                        cells: [
                          DataCell(Text(time)),
                          DataCell(Text(data['nama'] ?? '-')),
                          DataCell(Text(data['nim'] ?? '-')),
                          DataCell(Text(data['kelas'] ?? '-')),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green[100],
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                data['status'] ?? 'Hadir',
                                style: TextStyle(
                                  color: Colors.green[800],
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- WIDGET HELPER UI ---
  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required String hint,
    required String? value,
    required List<DropdownMenuItem<String>>? items,
    required Function(String?) onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white, // Background Putih
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade400), // Border Abu-abu
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          dropdownColor: Colors.white,
          value: value,
          hint: Text(hint, style: TextStyle(color: Colors.grey[600])),
          icon: Icon(
            Icons.keyboard_arrow_down,
            color: Colors.blue[800],
          ), // Icon Biru
          style: const TextStyle(color: Colors.black87, fontSize: 15),
          isExpanded: true,
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
