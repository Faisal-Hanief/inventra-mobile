import 'dart:io' show File;

import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/auth_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/pilih_barang.dart';
import '../scan/scan_dokumen.dart';

/// Catat barang masuk dari distributor: jumlah di surat jalan vs jumlah diterima,
/// plus foto dokumentasi (surat jalan, tanda terima ekspedisi, barang).
class BarangMasukScreen extends StatefulWidget {
  const BarangMasukScreen({super.key, this.autoScan = false});
  final bool autoScan;

  @override
  State<BarangMasukScreen> createState() => _BarangMasukScreenState();
}

class _Item {
  _Item(this.b)
      : dokumen = TextEditingController(),
        diterima = TextEditingController(),
        berat = TextEditingController();
  final Map<String, dynamic> b;
  final TextEditingController dokumen;
  final TextEditingController diterima;
  final TextEditingController berat; // total kg di surat jalan (barang per bal, info saja)
  bool diterimaDiubah = false;

  bool get perKg => b['harga_per_kg'] == true;

  double get selisih => bacaAngka(dokumen.text) - bacaAngka(diterima.text);

  void dispose() {
    dokumen.dispose();
    diterima.dispose();
    berat.dispose();
  }
}

class _Foto {
  _Foto(this.file, this.jenis);
  final XFile file;
  String jenis;
}

const _jenisFoto = {
  'surat_jalan': 'Surat jalan',
  'tanda_terima_ekspedisi': 'Tanda terima',
  'barang': 'Barang',
  'lainnya': 'Lainnya',
};

class _BarangMasukScreenState extends State<BarangMasukScreen> {
  List<Map<String, dynamic>> _distributor = [];
  int? _distributorId;
  DateTime _tanggal = DateTime.now();
  final _noDokumen = TextEditingController();
  final _asal = TextEditingController();
  final _ekspedisi = TextEditingController();
  final _pengantar = TextEditingController();
  final _noKendaraan = TextEditingController();
  final _noTandaTerima = TextEditingController();
  late final _penerima = TextEditingController(text: context.read<AuthProvider>().user?.name ?? '');
  final _catatan = TextEditingController();
  final List<_Item> _item = [];
  final List<_Foto> _foto = [];
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    _muatDistributor();
    if (widget.autoScan) WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
  }

  @override
  void dispose() {
    for (final c in [_noDokumen, _asal, _ekspedisi, _pengantar, _noKendaraan, _noTandaTerima, _penerima, _catatan]) {
      c.dispose();
    }
    for (final i in _item) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _muatDistributor() async {
    try {
      final data = await Api.instance.get('/distributor') as List;
      if (mounted) setState(() => _distributor = data.cast<Map<String, dynamic>>());
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    }
  }

  Future<void> _distributorBaru() async {
    final nama = TextEditingController();
    final kota = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Distributor baru'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nama, autofocus: true, decoration: const InputDecoration(labelText: 'Nama distributor')),
          const SizedBox(height: 12),
          TextField(controller: kota, decoration: const InputDecoration(labelText: 'Kota (opsional)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || nama.text.trim().isEmpty) return;
    try {
      final d = await Api.instance.post('/distributor', data: {
        'nama': nama.text.trim(),
        if (kota.text.trim().isNotEmpty) 'kota': kota.text.trim(),
      }) as Map<String, dynamic>;
      await _muatDistributor();
      if (!mounted) return;
      setState(() {
        _distributorId = d['id'] as int;
        if (d['kota'] != null && _asal.text.isEmpty) _asal.text = d['kota'] as String;
      });
    } on ApiException catch (e) {
      if (mounted) tampilPesan(context, e.message, error: true);
    }
  }

  Future<void> _pilihTanggal() async {
    final t = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime.now().subtract(const Duration(days: 60)),
      lastDate: DateTime.now(),
    );
    if (t != null) setState(() => _tanggal = t);
  }

  _Item _buatItem(Map<String, dynamic> b, {double? jumlah}) {
    final item = _Item(b);
    // Jumlah diterima mengikuti jumlah dokumen, kecuali petugas mengubahnya sendiri
    item.dokumen.addListener(() {
      if (!item.diterimaDiubah) item.diterima.text = item.dokumen.text;
    });
    if (jumlah != null) item.dokumen.text = angkaIsian(jumlah);
    return item;
  }

  Future<void> _tambahBarang() async {
    final b = await pilihBarang(context, sembunyikan: _item.map((i) => i.b['id'] as int).toSet());
    if (b == null) return;
    setState(() => _item.add(_buatItem(b)));
  }

  // ---------- Scan AI ----------
  int? _aiScanId;
  final List<Map<String, dynamic>> _belumDikenali = [];
  String? _judulAI;
  List<String> _diisiAI = [];
  List<String> _peringatanAI = [];
  bool _ekspedisiTerbuka = false;

  Future<void> _scan() async {
    final h = await scanDokumen(context, jenis: 'surat_jalan', distributorId: _distributorId);
    if (h == null || !mounted) return;
    final hasil = h['hasil'] as Map<String, dynamic>;
    final saran = h['saran'] as Map<String, dynamic>;

    // Ambil data lengkap barang yang cocok (untuk stok & satuan)
    final baru = <_Item>[];
    final belum = <Map<String, dynamic>>[];
    final peringatan = <String>[];
    for (final i in (saran['items'] as List).cast<Map<String, dynamic>>()) {
      final cocok = i['barang'] as Map<String, dynamic>?;
      if (cocok == null) {
        belum.add(i);
        continue;
      }
      if (_item.any((x) => x.b['id'] == cocok['barang_id']) || baru.any((x) => x.b['id'] == cocok['barang_id'])) continue;
      try {
        final b = await Api.instance.get('/barang/${cocok['barang_id']}') as Map<String, dynamic>;
        // Barang per bal: stok dihitung dari jumlah bal (kolom BANYAK), kg hanya info
        final perKg = b['harga_per_kg'] == true;
        final jml = (((perKg ? i['jumlah_kemasan'] : null) ?? i['jumlah']) as num?)?.toDouble();
        final item = _buatItem(b, jumlah: jml);
        if (jml == null) {
          final kemasan = i['jumlah_kemasan'] == null ? '' : ' (dokumen: ${angka(toDouble(i['jumlah_kemasan']))} kemasan)';
          peringatan.add('Jumlah ${b['nama']} tidak tertulis dalam ${b['satuan'] ?? 'satuan stok'}$kemasan. Isi manual.');
        }
        if (perKg && i['berat_kg'] != null) item.berat.text = angkaIsian((i['berat_kg'] as num).toDouble());
        baru.add(item);
      } on ApiException {
        belum.add(i);
      }
    }
    if (!mounted) return;

    final diisi = <String>[];
    void isiAI(TextEditingController c, Object? v, String label) {
      if (c.text.trim().isEmpty && v != null && '$v'.trim().isNotEmpty) {
        c.text = '$v'.trim();
        diisi.add(label);
      }
    }

    final ekspedisi = hasil['jenis_dokumen'] == 'tanda_terima_ekspedisi';
    final namaDist = hasil['nama_distributor'];
    final d = saran['distributor'] as Map<String, dynamic>?;
    if (d == null && namaDist != null) {
      peringatan.insert(0, 'Pengirim "$namaDist" tidak dikenali. Pilih distributor atau tekan +.');
    } else if (d != null && (d['yakin'] as num) < 80) {
      peringatan.insert(0, 'Pengirim tertulis "$namaDist", disarankan ${d['nama']}. Pastikan benar.');
    }

    // Tanggal hanya dipakai bila masuk akal (60 hari terakhir s.d. hari ini)
    final tgl = DateTime.tryParse('${hasil['tanggal']}');
    final batasAwal = DateTime.now().subtract(const Duration(days: 60));
    final tglWajar = tgl != null && !tgl.isAfter(DateTime.now()) && tgl.isAfter(batasAwal);
    if (tgl != null && !tglWajar) {
      peringatan.add('Tanggal terbaca ${tanggalSingkat(tgl.toIso8601String())}, tidak wajar. Tanggal terima tidak diubah.');
    }
    if (baru.isEmpty && belum.isEmpty) peringatan.add('Tidak ada barang yang terbaca. Tambahkan barang manual.');
    if ((hasil['catatan_pembacaan'] as String?)?.trim().isNotEmpty == true) {
      peringatan.add('Catatan AI: ${hasil['catatan_pembacaan']}');
    }

    setState(() {
      _aiScanId = h['ai_scan_id'] as int;
      if (d != null) {
        _distributorId = d['id'] as int;
        diisi.add('distributor');
      }
      isiAI(_noDokumen, hasil['no_surat_jalan'], 'no. surat jalan');
      isiAI(_asal, hasil['kota_asal'], 'asal');
      isiAI(_pengantar, hasil['nama_pengantar'], 'pengantar');
      isiAI(_ekspedisi, hasil['nama_ekspedisi'], 'ekspedisi');
      isiAI(_noTandaTerima, hasil['no_tanda_terima'], 'no. tanda terima');
      isiAI(_noKendaraan, hasil['no_kendaraan'], 'no. kendaraan');
      if (tglWajar) {
        _tanggal = tgl;
        diisi.add('tanggal');
      }
      if (baru.isNotEmpty) diisi.add('${baru.length} barang');
      _ekspedisiTerbuka = ekspedisi || _ekspedisi.text.isNotEmpty || _noTandaTerima.text.isNotEmpty;
      _item.addAll(baru);
      _belumDikenali
        ..clear()
        ..addAll(belum);
      _judulAI = ekspedisi ? 'Terbaca: tanda terima ekspedisi' : 'Terbaca: surat jalan distributor';
      _diisiAI = diisi;
      _peringatanAI = peringatan;
    });
  }

  Future<void> _pilihUntuk(Map<String, dynamic> i) async {
    final b = await pilihBarang(context, sembunyikan: _item.map((x) => x.b['id'] as int).toSet());
    if (b == null || !mounted) return;
    setState(() {
      _item.add(_buatItem(b, jumlah: (i['jumlah'] as num?)?.toDouble()));
      _belumDikenali.remove(i);
    });
    // Ingat nama ini supaya scan berikutnya langsung dikenali
    ingatNamaBarang(i['nama_dokumen'] as String, b['id'] as int, distributorId: _distributorId);
  }

  Future<void> _ambilFoto(ImageSource sumber) async {
    if (_foto.length >= 6) {
      tampilPesan(context, 'Maksimal 6 foto.');
      return;
    }
    try {
      final f = await ImagePicker().pickImage(source: sumber, maxWidth: 1600, imageQuality: 70);
      if (f == null) return;
      setState(() => _foto.add(_Foto(f, _foto.isEmpty ? 'surat_jalan' : 'barang')));
    } on PlatformException {
      if (mounted) {
        tampilPesan(context, 'Kamera belum diizinkan. Buka Scan QR sekali lalu izinkan kamera, atau pilih dari galeri.',
            error: true);
      }
    }
  }

  String? _cek() {
    if (_pengantar.text.trim().isEmpty) return 'Isi nama pengantar / sopir.';
    if (_penerima.text.trim().isEmpty) return 'Isi nama penerima barang.';
    if (_item.isEmpty) return 'Tambahkan minimal satu barang.';
    for (final i in _item) {
      if (i.dokumen.text.trim().isEmpty || i.diterima.text.trim().isEmpty) {
        return 'Isi jumlah ${i.b['nama']}.';
      }
    }
    return null;
  }

  Future<void> _simpan() async {
    final salah = _cek();
    if (salah != null) {
      tampilPesan(context, salah, error: true);
      return;
    }
    setState(() => _menyimpan = true);
    try {
      final fd = FormData();
      void isi(String k, String? v) {
        if (v != null && v.trim().isNotEmpty) fd.fields.add(MapEntry(k, v.trim()));
      }

      isi('tanggal_terima', _tanggal.toIso8601String().substring(0, 10));
      isi('distributor_id', _distributorId?.toString());
      isi('no_dokumen', _noDokumen.text);
      isi('asal_pengiriman', _asal.text);
      isi('nama_ekspedisi', _ekspedisi.text);
      isi('nama_pengantar', _pengantar.text);
      isi('no_kendaraan', _noKendaraan.text);
      isi('no_tanda_terima', _noTandaTerima.text);
      isi('nama_penerima', _penerima.text);
      isi('catatan', _catatan.text);
      isi('ai_scan_id', _aiScanId?.toString());
      for (var n = 0; n < _item.length; n++) {
        final i = _item[n];
        isi('items[$n][barang_id]', '${i.b['id']}');
        isi('items[$n][jumlah_dokumen]', '${bacaAngka(i.dokumen.text)}');
        isi('items[$n][jumlah_diterima]', '${bacaAngka(i.diterima.text)}');
        if (i.perKg && i.berat.text.trim().isNotEmpty) isi('items[$n][berat_kg]', '${bacaAngka(i.berat.text)}');
      }
      for (var n = 0; n < _foto.length; n++) {
        fd.files.add(MapEntry('foto[$n]', await MultipartFile.fromFile(_foto[n].file.path, filename: _foto[n].file.name)));
        isi('foto_jenis[$n]', _foto[n].jenis);
      }

      final hasil = await Api.instance.post('/barang-masuk', data: fd) as Map<String, dynamic>;
      if (!mounted) return;
      final adaSelisih = _item.any((i) => i.selisih.abs() > 0.001);
      tampilPesan(context,
          '${hasil['no_masuk']} tersimpan. ${adaSelisih ? 'Ada selisih dengan surat jalan.' : 'Stok bertambah.'}');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      final rinci = e.errors?.values.expand((v) => v is List ? v : [v]).join('\n');
      if (mounted) tampilPesan(context, rinci?.isNotEmpty == true ? rinci! : e.message, error: true);
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selisih = _item.where((i) => i.selisih.abs() > 0.001).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Barang masuk')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 140), children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _scan,
          icon: const Icon(Icons.document_scanner_outlined),
          label: const Text('Scan surat jalan (isi otomatis)'),
        ),
        if (_judulAI != null)
          KartuHasilAI(
            judul: _judulAI!,
            diisi: _diisiAI,
            peringatan: _peringatanAI,
            onTutup: () => setState(() => _judulAI = null),
          ),
        const JudulBagian('Dokumen'),
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFDBEAFE), borderRadius: BorderRadius.circular(14)),
          child: const Row(children: [
            Icon(Icons.tag_rounded, color: AppColors.blue, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text('Nomor barang masuk dibuat otomatis saat disimpan (mis. BM-20261216-001).',
                  style: TextStyle(color: AppColors.navy, fontSize: 13)),
            ),
          ]),
        ),
        Row(children: [
          Expanded(
            child: DropdownButtonFormField<int?>(
              initialValue: _distributorId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Distributor'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Pilih distributor')),
                for (final d in _distributor)
                  DropdownMenuItem<int?>(value: d['id'] as int, child: Text(d['nama'] as String, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() {
                _distributorId = v;
                for (final d in _distributor) {
                  if (d['id'] == v && d['kota'] != null && _asal.text.isEmpty) _asal.text = d['kota'] as String;
                }
              }),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(tooltip: 'Distributor baru', onPressed: _distributorBaru, icon: const Icon(Icons.add_rounded)),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _noDokumen,
              decoration: const InputDecoration(labelText: 'No. surat jalan', helperText: 'Dari distributor'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: _pilihTanggal,
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Tanggal terima', suffixIcon: Icon(Icons.event_rounded)),
                child: Text(tanggalSingkat(_tanggal.toIso8601String())),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _asal, decoration: const InputDecoration(labelText: 'Asal pengiriman (kota)')),
        const SizedBox(height: 4),
        const JudulBagian('Pengantar & penerima'),
        TextField(controller: _pengantar, decoration: const InputDecoration(labelText: 'Nama pengantar / sopir *')),
        const SizedBox(height: 12),
        TextField(
          controller: _penerima,
          decoration: const InputDecoration(labelText: 'Nama penerima di gudang *', prefixIcon: Icon(Icons.person_outline_rounded)),
        ),
        const SizedBox(height: 4),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: ValueKey(_ekspedisiTerbuka),
            initiallyExpanded: _ekspedisiTerbuka,
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            title: const Text('Dikirim lewat ekspedisi?', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Isi jika barang dikirim jasa ekspedisi', style: TextStyle(color: AppColors.muted)),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            children: [
              TextField(controller: _ekspedisi, decoration: const InputDecoration(labelText: 'Nama ekspedisi')),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: TextField(controller: _noTandaTerima, decoration: const InputDecoration(labelText: 'No. tanda terima'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _noKendaraan, decoration: const InputDecoration(labelText: 'No. kendaraan'))),
              ]),
            ],
          ),
        ),
        JudulBagian(
          'Barang diterima',
          aksi: TextButton.icon(onPressed: _tambahBarang, icon: const Icon(Icons.add_rounded), label: const Text('Tambah')),
        ),
        if (_belumDikenali.isNotEmpty)
          KartuBelumDikenali(
            items: _belumDikenali,
            onPilih: _pilihUntuk,
            onHapus: (i) => setState(() => _belumDikenali.remove(i)),
          ),
        if (_item.isEmpty && _belumDikenali.isEmpty)
          const KartuPutih(
            child: Text('Belum ada barang. Tekan "Tambah", lalu cari atau scan QR barang.',
                style: TextStyle(color: AppColors.muted)),
          ),
        for (final i in _item)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KartuPutih(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.b['nama'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${i.b['kode_barang']} · stok ${angka(toDouble(i.b['stok']))} ${i.b['satuan'] ?? ''}',
                          style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                    ]),
                  ),
                  if (i.selisih.abs() > 0.001)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: AppColors.menipisBg, borderRadius: BorderRadius.circular(999)),
                      child: Text('Selisih ${angka(i.selisih)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.menipis)),
                    ),
                  IconButton(
                    onPressed: () => setState(() {
                      _item.remove(i);
                      i.dispose();
                    }),
                    icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                  ),
                ]),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: i.dokumen,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(labelText: 'Di surat jalan', suffixText: i.b['satuan'] as String?, isDense: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: i.diterima,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() => i.diterimaDiubah = true),
                        decoration: InputDecoration(labelText: 'Diterima', suffixText: i.b['satuan'] as String?, isDense: true),
                      ),
                    ),
                  ]),
                ),
                if (i.perKg)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 10, 8, 0),
                    child: TextField(
                      controller: i.berat,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Total berat (info)',
                        suffixText: 'kg',
                        helperText: 'Stok dihitung per bal; berat dicatat saat dijual',
                        isDense: true,
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        JudulBagian(
          'Foto dokumentasi',
          aksi: Text('${_foto.length}/6', style: const TextStyle(color: AppColors.muted)),
        ),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _ambilFoto(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Kamera'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _ambilFoto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galeri'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        for (final f in _foto)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KartuPutih(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.file(File(f.file.path), width: 64, height: 64, fit: BoxFit.cover),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final e in _jenisFoto.entries)
                      ChoiceChip(
                        label: Text(e.value, style: const TextStyle(fontSize: 12)),
                        selected: f.jenis == e.key,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => f.jenis = e.key),
                      ),
                  ]),
                ),
                IconButton(
                  onPressed: () => setState(() => _foto.remove(f)),
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.habis),
                ),
              ]),
            ),
          ),
        const JudulBagian('Catatan'),
        TextField(controller: _catatan, maxLines: 2, decoration: const InputDecoration(hintText: 'Opsional, mis. kemasan sobek 2')),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (selisih > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('$selisih barang berbeda dengan surat jalan',
                    style: const TextStyle(color: AppColors.menipis, fontWeight: FontWeight.w600)),
              ),
            TombolGradient(label: 'Simpan barang masuk', icon: Icons.check_rounded, memuat: _menyimpan, onPressed: _simpan),
          ]),
        ),
      ),
    );
  }
}
