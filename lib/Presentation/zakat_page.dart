import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../services/zakat_service.dart';
import '../widgets/zakat/zakat_info_card.dart';
import '../widgets/zakat/zakat_result_card.dart';

// ================================================================
// 🕋 KALKULATOR ZAKAT & FIDYAH
// 1. Pilih jenis perhitungan (ZakatPage)
// 2. Input & validasi (ZakatInputPage)
// 3. Riwayat perhitungan (di ZakatPage, selama aplikasi berjalan)
// ================================================================

enum ZakatJenis { penghasilan, emas, fidyah }

extension ZakatJenisX on ZakatJenis {
  String get judul {
    switch (this) {
      case ZakatJenis.penghasilan:
        return 'Zakat Penghasilan';
      case ZakatJenis.emas:
        return 'Zakat Emas & Perak';
      case ZakatJenis.fidyah:
        return 'Fidyah';
    }
  }

  String get deskripsi {
    switch (this) {
      case ZakatJenis.penghasilan:
        return 'Hitung zakat dari penghasilan bersih per bulan (2,5%).';
      case ZakatJenis.emas:
        return 'Hitung zakat emas atau perak yang sudah mencapai nisab.';
      case ZakatJenis.fidyah:
        return 'Hitung fidyah untuk puasa yang ditinggalkan.';
    }
  }

  IconData get ikon {
    switch (this) {
      case ZakatJenis.penghasilan:
        return Icons.payments_outlined;
      case ZakatJenis.emas:
        return Icons.workspace_premium_outlined;
      case ZakatJenis.fidyah:
        return Icons.restaurant_outlined;
    }
  }
}

class ZakatRiwayat {
  final ZakatJenis jenis;
  final DateTime waktu;
  final double nilai;
  final bool wajib;
  final String rincian;

  const ZakatRiwayat({
    required this.jenis,
    required this.waktu,
    required this.nilai,
    required this.wajib,
    required this.rincian,
  });
}

final NumberFormat _rupiah = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

String _two(int n) => n.toString().padLeft(2, '0');

String _tanggal(DateTime t) =>
    '${_two(t.day)}/${_two(t.month)}/${t.year} ${_two(t.hour)}:${_two(t.minute)}';

double _rupiahInput(String s) => double.tryParse(s.trim()) ?? 0;

double _gramInput(String s) =>
    double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

String? _validasi(String? v, {bool boleh0 = false}) {
  final t = (v ?? '').trim().replaceAll(',', '.');
  if (t.isEmpty) return 'Wajib diisi';
  final n = double.tryParse(t);
  if (n == null) return 'Masukkan angka yang valid';
  if (n < 0) return 'Tidak boleh negatif';
  if (!boleh0 && n == 0) return 'Harus lebih dari 0';
  return null;
}

// ================================================================
// 1. HALAMAN PILIH JENIS PERHITUNGAN + RIWAYAT
// ================================================================

class ZakatPage extends StatefulWidget {
  const ZakatPage({super.key});

  @override
  State<ZakatPage> createState() => _ZakatPageState();
}

class _ZakatPageState extends State<ZakatPage> {
  final List<ZakatRiwayat> _riwayat = [];
  double? _nisabValue;
  double? _goldPrice;
  double? _silverPrice;
  String? _lastUpdate;
  bool _isOffline = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    try {
      final data = await ZakatService.fetchGoldAndNisab();
      if (!mounted) return;
      setState(() {
        _nisabValue = (data['nisabValue'] as num?)?.toDouble();
        _goldPrice = (data['goldPrice'] as num?)?.toDouble();
        _silverPrice = (data['silverPrice'] as num?)?.toDouble();
        _lastUpdate = data['lastUpdate'] as String?;
        _isOffline = data['isOffline'] as bool? ?? false;
      });
    } catch (_) {
      _showPesan('Gagal memuat data nisab');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showPesan(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  void _bukaInput(ZakatJenis jenis) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ZakatInputPage(
          jenis: jenis,
          nisabValue: _nisabValue,
          goldPrice: _goldPrice,
          silverPrice: _silverPrice,
          onSimpan: (item) => setState(() => _riwayat.insert(0, item)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.amber,
        title: const Text(
          'Zakat & Fidyah',
          style: TextStyle(fontFamily: 'PoppinsSemiBold', color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _isLoading ? null : _initData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_nisabValue != null) ...[
                  ZakatInfoCard(
                    nisabValue: _nisabValue!,
                    lastUpdate: _lastUpdate,
                    isOffline: _isOffline,
                    currencyFormat: _rupiah,
                  ),
                  const SizedBox(height: 24),
                ],
                const Text(
                  'Pilih Jenis Perhitungan',
                  style: TextStyle(fontFamily: 'PoppinsBold', fontSize: 16),
                ),
                const SizedBox(height: 12),
                for (final jenis in ZakatJenis.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _JenisCard(
                      jenis: jenis,
                      onTap: () => _bukaInput(jenis),
                    ),
                  ),
                const SizedBox(height: 24),
                _buildRiwayat(),
              ],
            ),
    );
  }

  Widget _buildRiwayat() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Riwayat Perhitungan',
              style: TextStyle(fontFamily: 'PoppinsBold', fontSize: 16),
            ),
            if (_riwayat.isNotEmpty)
              TextButton(
                onPressed: () => setState(_riwayat.clear),
                child: const Text('Hapus semua'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_riwayat.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Text(
              'Belum ada perhitungan. Hasil perhitungan akan tampil di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'PoppinsMedium',
                fontSize: 13,
                color: Colors.grey,
              ),
            ),
          )
        else
          for (final item in _riwayat)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RiwayatTile(
                item: item,
                onHapus: () => setState(() => _riwayat.remove(item)),
              ),
            ),
      ],
    );
  }
}

class _JenisCard extends StatelessWidget {
  final ZakatJenis jenis;
  final VoidCallback onTap;

  const _JenisCard({required this.jenis, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.amber.withAlpha(40),
                child: Icon(jenis.ikon, color: Colors.amber),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      jenis.judul,
                      style: const TextStyle(
                        fontFamily: 'PoppinsBold',
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      jenis.deskripsi,
                      style: const TextStyle(
                        fontFamily: 'PoppinsMedium',
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}

class _RiwayatTile extends StatelessWidget {
  final ZakatRiwayat item;
  final VoidCallback onHapus;

  const _RiwayatTile({required this.item, required this.onHapus});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Icon(item.jenis.ikon, color: Colors.amber),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.jenis.judul,
                  style: const TextStyle(fontFamily: 'PoppinsBold', fontSize: 14),
                ),
                Text(
                  item.rincian,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Text(
                  _tanggal(item.waktu),
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _rupiah.format(item.nilai),
                style: const TextStyle(
                  fontFamily: 'PoppinsBold',
                  color: Colors.amber,
                ),
              ),
              Text(
                item.wajib ? 'Wajib' : 'Belum nisab',
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            onPressed: onHapus,
          ),
        ],
      ),
    );
  }
}

// ================================================================
// 2. HALAMAN INPUT & VALIDASI
// ================================================================

class ZakatInputPage extends StatefulWidget {
  final ZakatJenis jenis;
  final double? nisabValue;
  final double? goldPrice;
  final double? silverPrice;
  final ValueChanged<ZakatRiwayat> onSimpan;

  const ZakatInputPage({
    super.key,
    required this.jenis,
    required this.nisabValue,
    required this.goldPrice,
    required this.silverPrice,
    required this.onSimpan,
  });

  @override
  State<ZakatInputPage> createState() => _ZakatInputPageState();
}

class _ZakatInputPageState extends State<ZakatInputPage> {
  final _formKey = GlobalKey<FormState>();

  // Penghasilan
  final _penghasilan = TextEditingController();
  final _pengeluaran = TextEditingController(text: '0');

  // Emas & perak
  final _gramMiliki = TextEditingController();
  final _gramDipakai = TextEditingController(text: '0');
  bool _isGold = true;

  // Fidyah
  final _hari = TextEditingController();
  final _hargaBeras = TextEditingController();

  ZakatRiwayat? _hasil;

  @override
  void dispose() {
    _penghasilan.dispose();
    _pengeluaran.dispose();
    _gramMiliki.dispose();
    _gramDipakai.dispose();
    _hari.dispose();
    _hargaBeras.dispose();
    super.dispose();
  }

  void _pesan(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  void _reset() {
    setState(() {
      _hasil = null;
      _penghasilan.clear();
      _pengeluaran.text = '0';
      _gramMiliki.clear();
      _gramDipakai.text = '0';
      _hari.clear();
      _hargaBeras.clear();
    });
    _formKey.currentState?.reset();
  }

  void _hitung() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();

    ZakatRiwayat? item;
    try {
      switch (widget.jenis) {
        case ZakatJenis.penghasilan:
          item = _hitungPenghasilan();
          break;
        case ZakatJenis.emas:
          item = _hitungEmas();
          break;
        case ZakatJenis.fidyah:
          item = _hitungFidyah();
          break;
      }
    } on StateError {
      return; // pesan error sudah ditampilkan
    }

    setState(() => _hasil = item);
    widget.onSimpan(item);
  }

  ZakatRiwayat _hitungPenghasilan() {
    final income = _rupiahInput(_penghasilan.text);
    final expense = _rupiahInput(_pengeluaran.text);
    final nisab = widget.nisabValue;

    if (expense > income) {
      _pesan('Pengeluaran tidak boleh lebih besar dari penghasilan');
      throw StateError('validasi');
    }
    if (nisab == null) {
      _pesan('Data nisab belum tersedia');
      throw StateError('validasi');
    }

    final r = ZakatService.calculateZakat(income, expense, nisab);
    return ZakatRiwayat(
      jenis: ZakatJenis.penghasilan,
      waktu: DateTime.now(),
      nilai: (r['zakatAmount'] as num).toDouble(),
      wajib: r['isAboveNisab'] as bool,
      rincian:
          '(${_rupiah.format(income)} - ${_rupiah.format(expense)}) × 2,5%',
    );
  }

  ZakatRiwayat _hitungEmas() {
    final owned = _gramInput(_gramMiliki.text);
    final used = _gramInput(_gramDipakai.text);
    final harga = _isGold ? widget.goldPrice : widget.silverPrice;

    if (used > owned) {
      _pesan('Emas yang dipakai tidak boleh lebih banyak dari yang dimiliki');
      throw StateError('validasi');
    }
    if (harga == null) {
      _pesan('Harga ${_isGold ? 'emas' : 'perak'} belum tersedia');
      throw StateError('validasi');
    }

    final r = ZakatService.calculateEmasPerak(
      totalOwned: owned,
      totalUsed: used,
      nisabGram: _isGold ? 85.0 : 595.0,
    );
    return ZakatRiwayat(
      jenis: ZakatJenis.emas,
      waktu: DateTime.now(),
      nilai: (r['zakatAmount'] as num).toDouble() * harga,
      wajib: r['isAboveNisab'] as bool,
      rincian:
          '(${owned.toStringAsFixed(1)} gr - ${used.toStringAsFixed(1)} gr) × '
          '${_rupiah.format(harga)}/gr × 2,5%',
    );
  }

  ZakatRiwayat _hitungFidyah() {
    const beratPerHari = 7.5; // kg beras per hari
    final hari = int.tryParse(_hari.text.trim()) ?? 0;
    final harga = _rupiahInput(_hargaBeras.text);

    return ZakatRiwayat(
      jenis: ZakatJenis.fidyah,
      waktu: DateTime.now(),
      nilai: hari * beratPerHari * harga,
      wajib: true,
      rincian:
          '$hari hari × ${beratPerHari.toStringAsFixed(1)} kg × '
          '${_rupiah.format(harga)}/kg',
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    String? suffix,
    bool decimal = false,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: decimal
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.number,
      inputFormatters: [
        decimal
            ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))
            : FilteringTextInputFormatter.digitsOnly,
      ],
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
        filled: true,
        fillColor: Colors.grey[100],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  List<Widget> _fieldsSesuaiJenis() {
    switch (widget.jenis) {
      case ZakatJenis.penghasilan:
        return [
          _field(
            controller: _penghasilan,
            label: 'Penghasilan per bulan',
            hint: 'Contoh: 5000000',
            suffix: 'Rp',
            validator: (v) => _validasi(v),
          ),
          const SizedBox(height: 14),
          _field(
            controller: _pengeluaran,
            label: 'Kebutuhan / pengeluaran per bulan',
            hint: 'Isi 0 jika tidak ada',
            suffix: 'Rp',
            validator: (v) => _validasi(v, boleh0: true),
          ),
        ];

      case ZakatJenis.emas:
        return [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Emas')),
              ButtonSegment(value: false, label: Text('Perak')),
            ],
            selected: {_isGold},
            onSelectionChanged: (s) => setState(() => _isGold = s.first),
          ),
          const SizedBox(height: 14),
          _field(
            controller: _gramMiliki,
            label: 'Total dimiliki',
            hint: 'Contoh: 100',
            suffix: 'gram',
            decimal: true,
            validator: (v) => _validasi(v),
          ),
          const SizedBox(height: 14),
          _field(
            controller: _gramDipakai,
            label: 'Dipakai untuk kebutuhan',
            hint: 'Isi 0 jika tidak ada',
            suffix: 'gram',
            decimal: true,
            validator: (v) => _validasi(v, boleh0: true),
          ),
        ];

      case ZakatJenis.fidyah:
        return [
          _field(
            controller: _hari,
            label: 'Jumlah hari puasa yang ditinggalkan',
            hint: 'Contoh: 3',
            suffix: 'hari',
            validator: (v) => _validasi(v),
          ),
          const SizedBox(height: 14),
          _field(
            controller: _hargaBeras,
            label: 'Harga beras per kg',
            hint: 'Contoh: 15000',
            suffix: 'Rp',
            validator: (v) => _validasi(v),
          ),
          const SizedBox(height: 8),
          const Text(
            '1 hari fidyah = 7,5 kg beras (1 mud).',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.amber,
        title: Text(
          widget.jenis.judul,
          style: const TextStyle(
            fontFamily: 'PoppinsSemiBold',
            color: Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.jenis.deskripsi,
                      style: const TextStyle(
                        fontFamily: 'PoppinsMedium',
                        fontSize: 13,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ..._fieldsSesuaiJenis(),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: _hitung,
                child: const Text(
                  'Hitung',
                  style: TextStyle(fontFamily: 'PoppinsSemiBold'),
                ),
              ),
              TextButton(
                onPressed: _reset,
                child: const Text('Reset'),
              ),
              if (_hasil != null) ...[
                const SizedBox(height: 20),
                ZakatResultCard(
                  zakatAmount: _hasil!.nilai,
                  isAboveNisab: _hasil!.wajib,
                  calculationBreakdown: _hasil!.rincian,
                  currencyFormat: _rupiah,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}