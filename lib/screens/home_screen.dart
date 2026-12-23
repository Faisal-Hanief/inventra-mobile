import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../state/auth_provider.dart';
import '../widgets/common.dart';
import '../widgets/nav_shell.dart';
import '../widgets/logo.dart';

/// Beranda: isi berbeda untuk Pemilik dan Petugas Gudang.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  String _periode = 'bulanan';

  @override
  void initState() {
    super.initState();
    sinyalTab.addListener(_tabDibuka);
    _muat();
  }

  Future<void> _muat() async {
    try {
      final d = await Api.instance.get('/dashboard', query: {'periode': _periode}) as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _tabDibuka() {
    if (sinyalTab.index == 0 && mounted) _muat();
  }

  @override
  void dispose() {
    sinyalTab.removeListener(_tabDibuka);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final stok = _data?['stok'] as Map<String, dynamic>?;
    final notif = stok == null ? 0 : (stok['habis'] as int) + (stok['menipis'] as int);

    return RefreshIndicator(
      onRefresh: _muat,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: [
          // Header dan kartu dibungkus satu Column agar bagian kartu yang naik ke area header tetap bisa diketuk.
          Column(children: [
          GradientHeader(
            paddingBawah: 104,
            child: _Header(user: user, notif: notif),
          ),
          Transform.translate(
            offset: const Offset(0, -76),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _error != null
                  ? KartuPutih(child: PesanGagal(pesan: _error!, onUlang: _muat))
                  : _data == null
                      ? const KartuPutih(child: SizedBox(height: 160, child: Center(child: CircularProgressIndicator())))
                      : user.isPemilik
                          ? _BerandaPemilik(
                              data: _data!,
                              periode: _periode,
                              onPeriode: (p) {
                                setState(() => _periode = p);
                                _muat();
                              },
                            )
                          : _BerandaGudang(data: _data!),
            ),
          ),
          ]),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.user, required this.notif});
  final AppUser user;
  final int notif;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const LogoTile(),
        const SizedBox(width: 10),
        const Text('INVENTRA', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 3)),
        const Spacer(),
        Badge(
          isLabelVisible: notif > 0,
          label: Text('$notif'),
          backgroundColor: const Color(0xFFF43F5E),
          child: IconButton.filledTonal(
            tooltip: 'Notifikasi',
            style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: .16)),
            onPressed: () async {
              final beranda = context.findAncestorStateOfType<_HomeScreenState>();
              await context.push('/notifikasi');
              beranda?._muat();
            },
            icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
          ),
        ),
      ]),
      const SizedBox(height: 22),
      const Text('Selamat datang,', style: TextStyle(color: Color(0xFFDBEAFE), fontSize: 14)),
      const SizedBox(height: 2),
      Text(user.name, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .18),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: .25)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF4ADE80), shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('${user.labelPeran} · Mega Buwana',
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      ),
    ]);
  }
}

// ---------------- Pemilik ----------------

class _BerandaPemilik extends StatelessWidget {
  const _BerandaPemilik({required this.data, required this.periode, required this.onPeriode});
  final Map<String, dynamic> data;
  final String periode;
  final ValueChanged<String> onPeriode;

  @override
  Widget build(BuildContext context) {
    final omzet = data['omzet'] as Map<String, dynamic>;
    final grafik = (omzet['grafik'] as List).cast<Map<String, dynamic>>();
    final terlaris = (data['terlaris'] as List).cast<Map<String, dynamic>>();
    final persen = omzet['perubahan_persen'];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      KartuPutih(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(periode == 'bulanan' ? 'Omzet bulan ini' : 'Omzet tahun ini',
                  style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600, fontSize: 13)),
            ),
            SegmentedButton<String>(
              showSelectedIcon: false,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [
                ButtonSegment(value: 'bulanan', label: Text('Bulanan')),
                ButtonSegment(value: 'tahunan', label: Text('Tahunan')),
              ],
              selected: {periode},
              onSelectionChanged: (s) => onPeriode(s.first),
            ),
          ]),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(rupiahRingkas(toDouble(omzet['total'])), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            const SizedBox(width: 10),
            if (persen != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${toDouble(persen) >= 0 ? '▲' : '▼'} ${angka(toDouble(persen).abs())}%',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: toDouble(persen) >= 0 ? AppColors.aman : AppColors.habis)),
              ),
          ]),
          const SizedBox(height: 14),
          _GrafikBatang(data: grafik),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _Kotak('Cash', rupiahRingkas(toDouble(omzet['cash'])), const Color(0xFFF0F9FF), const Color(0xFF0369A1))),
            const SizedBox(width: 10),
            Expanded(child: _Kotak('Tempo', rupiahRingkas(toDouble(omzet['tempo'])), const Color(0xFFFFF7ED), const Color(0xFFC2410C))),
          ]),
        ]),
      ),
      const SizedBox(height: 22),
      const _AksiCepat(pemilik: true),
      const SizedBox(height: 22),
      _PerjalananAktif(list: (data['perjalanan_aktif'] as List).cast<Map<String, dynamic>>()),
      const SizedBox(height: 22),
      KartuPutih(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Barang paling laku', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (terlaris.isEmpty)
            const Text('Belum ada penjualan di periode ini.', style: TextStyle(color: AppColors.muted))
          else
            for (final (i, t) in terlaris.indexed) _BarisTerlaris(rank: i + 1, data: t, maks: toDouble(terlaris.first['omzet'])),
        ]),
      ),
    ]);
  }
}

class _GrafikBatang extends StatelessWidget {
  const _GrafikBatang({required this.data});
  final List<Map<String, dynamic>> data;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return const SizedBox(height: 60, child: Center(child: Text('Belum ada data grafik.', style: TextStyle(color: AppColors.muted))));
    }
    final maks = data.map((e) => toDouble(e['total'])).reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 130,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, d) in data.indexed)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text(rupiahRingkas(toDouble(d['total'])).replaceAll('Rp', ''),
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Container(
                  height: maks == 0 ? 4 : 80 * toDouble(d['total']) / maks + 4,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: i == data.length - 1 ? null : const Color(0xFFDBEAFE),
                    gradient: i == data.length - 1
                        ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.sky, AppColors.navy])
                        : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(_label(d['label'].toString()), style: const TextStyle(fontSize: 11, color: AppColors.muted)),
              ]),
            ),
          ),
      ]),
    );
  }

  String _label(String l) {
    const bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final p = l.split('-');
    return p.length == 2 ? bulan[int.parse(p[1]) - 1] : l;
  }
}

class _Kotak extends StatelessWidget {
  const _Kotak(this.judul, this.nilai, this.bg, this.fg);
  final String judul, nilai;
  final Color bg, fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(judul, style: TextStyle(fontSize: 11, color: fg, fontWeight: FontWeight.w600)),
          Text(nilai, style: TextStyle(fontSize: 15, color: fg, fontWeight: FontWeight.w800)),
        ]),
      );
}

class _BarisTerlaris extends StatelessWidget {
  const _BarisTerlaris({required this.rank, required this.data, required this.maks});
  final int rank;
  final Map<String, dynamic> data;
  final double maks;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (rank) {
      1 => (AppColors.menipisBg, AppColors.menipis),
      2 => (const Color(0xFFE2E8F0), const Color(0xFF334155)),
      3 => (const Color(0xFFFFEDD5), const Color(0xFF9A3412)),
      _ => (const Color(0xFFF1F5F9), AppColors.muted),
    };
    final omzet = toDouble(data['omzet']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(11)),
          child: Text('$rank', style: TextStyle(color: fg, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${data['nama']}', style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(rupiahRingkas(omzet), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.navy)),
            ]),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: maks == 0 ? 0 : omzet / maks,
                minHeight: 7,
                backgroundColor: const Color(0xFFEEF2FF),
                color: AppColors.blue,
              ),
            ),
            const SizedBox(height: 3),
            Text('Terjual ${angka(toDouble(data['jumlah']))} ${data['satuan'] ?? ''}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ),
      ]),
    );
  }
}

// ---------------- Petugas gudang ----------------

class _BerandaGudang extends StatelessWidget {
  const _BerandaGudang({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final aktif = (data['perjalanan_aktif'] as List).cast<Map<String, dynamic>>();
    final persiapan = aktif.where((p) => p['status'] == 'persiapan').toList();
    final stok = data['stok'] as Map<String, dynamic>;
    final masuk = (data['barang_masuk_terakhir'] as List? ?? []).cast<Map<String, dynamic>>();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      KartuPutih(
        child: persiapan.isEmpty
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Tugas utama hari ini', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                const Text('Belum ada perjalanan yang disiapkan.', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                TombolGradient(label: 'Buat perjalanan', icon: Icons.add_rounded, onPressed: () => context.go('/perjalanan')),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Expanded(
                      child: Text('Tugas utama hari ini', style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.menipisBg, borderRadius: BorderRadius.circular(999)),
                    child: const Text('Persiapan muat',
                        style: TextStyle(color: AppColors.menipis, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                ]),
                const SizedBox(height: 10),
                Text('Muat barang Rute ${persiapan.first['rute']['kode']}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('${persiapan.first['muatan_count']} jenis barang sudah dimuat',
                    style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 14),
                TombolGradient(
                  label: 'Lanjutkan muat',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => context.go('/perjalanan'),
                ),
              ]),
      ),
      const SizedBox(height: 22),
      const _AksiCepat(pemilik: false),
      const SizedBox(height: 22),
      if ((stok['habis'] as int) + (stok['menipis'] as int) > 0)
        InkWell(
          onTap: () => context.push('/stok-perlu'),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              border: Border.all(color: const Color(0xFFFED7AA)),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFC2410C)),
              const SizedBox(width: 12),
              Expanded(
                child: Text('${stok['habis']} barang habis, ${stok['menipis']} menipis',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF7C2D12))),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFFC2410C)),
            ]),
          ),
        ),
      const SizedBox(height: 22),
      KartuPutih(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Barang masuk terakhir', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (masuk.isEmpty) const Text('Belum ada barang masuk.', style: TextStyle(color: AppColors.muted)),
          for (final m in masuk)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(backgroundColor: Color(0xFFE0F2FE), child: Icon(Icons.download_rounded, color: Color(0xFF0369A1))),
              title: Text(m['distributor']?['nama'] ?? 'Tanpa distributor', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${m['no_masuk'] ?? '-'} · ${m['detail_count']} barang'),
              trailing: StatusPillSelisih(adaSelisih: m['ada_selisih'] == true || m['ada_selisih'] == 1),
            ),
        ]),
      ),
    ]);
  }
}

class StatusPillSelisih extends StatelessWidget {
  const StatusPillSelisih({super.key, required this.adaSelisih});
  final bool adaSelisih;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
            color: adaSelisih ? AppColors.menipisBg : AppColors.amanBg, borderRadius: BorderRadius.circular(999)),
        child: Text(adaSelisih ? 'Selisih' : 'Sesuai',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: adaSelisih ? AppColors.menipis : AppColors.aman)),
      );
}

// ---------------- Bersama ----------------

class _AksiCepat extends StatelessWidget {
  const _AksiCepat({required this.pemilik});
  final bool pemilik;

  @override
  Widget build(BuildContext context) {
    final aksi = pemilik
        ? [
            ('Scan AI', Icons.document_scanner_outlined, null, '/scan'),
            ('Barang masuk', Icons.download_rounded, const Color(0xFFE0F2FE), '/barang-masuk'),
            ('Perjalanan', Icons.local_shipping_outlined, const Color(0xFFEDE9FE), '/perjalanan'),
            ('Penjualan', Icons.receipt_long_outlined, const Color(0xFFFEF3C7), '/perjalanan'),
          ]
        : [
            ('Scan surat jalan', Icons.document_scanner_outlined, null, '/barang-masuk?scan=1'),
            ('Barang masuk', Icons.download_rounded, const Color(0xFFE0F2FE), '/barang-masuk'),
            ('Muat barang', Icons.inventory_2_outlined, const Color(0xFFEDE9FE), '/perjalanan'),
            ('Catat sisa', Icons.undo_rounded, const Color(0xFFDCFCE7), '/perjalanan'),
          ];
    const fg = {
      0xFFE0F2FE: Color(0xFF0369A1),
      0xFFEDE9FE: Color(0xFF6D28D9),
      0xFFFEF3C7: Color(0xFFB45309),
      0xFFDCFCE7: Color(0xFF15803D),
    };

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Aksi cepat', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      Row(children: [
        for (final (label, icon, bg, rute) in aksi)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () async {
                if (rute == '/perjalanan') {
                  context.go(rute);
                  return;
                }
                final beranda = context.findAncestorStateOfType<_HomeScreenState>();
                await context.push(rute);
                beranda?._muat(); // segarkan data setelah kembali
              },
              child: Column(children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: bg,
                    gradient: bg == null ? AppColors.gradient : null,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(icon, color: bg == null ? Colors.white : fg[bg.toARGB32()], size: 26),
                ),
                const SizedBox(height: 8),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
      ]),
    ]);
  }
}

class _PerjalananAktif extends StatelessWidget {
  const _PerjalananAktif({required this.list});
  final List<Map<String, dynamic>> list;

  @override
  Widget build(BuildContext context) {
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      for (final p in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: InkWell(
            onTap: () => context.go('/perjalanan'),
            borderRadius: BorderRadius.circular(22),
            child: KartuPutih(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(color: const Color(0xFFEDE9FE), borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.local_shipping_outlined, color: Color(0xFF6D28D9)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Rute ${p['rute']['kode']} ${p['status'] == 'berjalan' ? 'sedang berjalan' : 'sedang disiapkan'}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text('${p['muatan_count']} jenis barang dimuat',
                        style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ]),
            ),
          ),
        ),
    ]);
  }
}
