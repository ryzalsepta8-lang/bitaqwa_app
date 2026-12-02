import 'dart:async';

import 'package:flutter/material.dart';
import '../services/location_service.dart';
import '../services/prayer_service.dart';
import '../services/weather_service.dart';
import '../widgets/sholat/prayer_schedule_view.dart';
import '../widgets/sholat/weather_card.dart';

// ================================================================
// 🕌 SHOLAT PAGE — Jadwal Sholat Indonesia
// ================================================================
// Fitur:
// ✅ Pilih kota dari dropdown atau cari kota
// ✅ Gunakan lokasi saat ini (GPS)
// ✅ Status Loading, Sukses, dan Error (dengan tombol coba lagi)
// ✅ Countdown menuju waktu sholat terdekat berikutnya
// ✅ Tampilkan jadwal sholat sebulan penuh per kota
// ✅ Kartu cuaca saat ini (Open-Meteo)
// ================================================================

enum _LoadStatus { idle, loading, success, error }

class _NextPrayer {
  final String name;
  final DateTime time;
  const _NextPrayer(this.name, this.time);
}

String _two(int n) => n.toString().padLeft(2, '0');

String _formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return '${_two(h)}:${_two(m)}:${_two(s)}';
}

class SholatPage extends StatefulWidget {
  const SholatPage({super.key});

  @override
  State<SholatPage> createState() => _SholatPageState();
}

class _SholatPageState extends State<SholatPage> {
  // ================================================================
  // [🔹] STATE VARIABLE
  // ================================================================
  String? _selectedCityName;
  List<dynamic> _prayerTimes = [];
  List<String> _citySuggestions = [];
  _LoadStatus _status = _LoadStatus.idle;
  String? _errorMessage;
  VoidCallback? _lastAction;
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;
  DateTime? _filterDate;
  WeatherData? _weather;
  Timer? _countdownTimer;
  _NextPrayer? _nextPrayer;

  // Singkatan bulan Indonesia & Inggris -> nomor bulan
  static const _monthPrefix = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'mei': 5, 'may': 5,
    'jun': 6, 'jul': 7, 'agu': 8, 'aug': 8, 'sep': 9, 'okt': 10,
    'oct': 10, 'nov': 11, 'des': 12, 'dec': 12,
  };

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadSuggestions() async {
    final suggestions = await PrayerService.fetchCitySuggestions();
    if (mounted) {
      setState(() => _citySuggestions = suggestions);
    }
  }

  Future<void> _selectFilterDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? DateTime.now(),
      firstDate: DateTime(_selectedYear, _selectedMonth, 1),
      lastDate: DateTime(_selectedYear, _selectedMonth + 1, 0),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Colors.amber,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _filterDate) {
      setState(() => _filterDate = picked);
    }
  }

  // ================================================================
  // [🔹] AKSI PENGAMBILAN DATA
  // ================================================================

  void _selectCity(String city) {
    _lastAction = () => _fetchPrayerSchedule(city);
    _fetchPrayerSchedule(city);
  }

  Future<void> _fetchWithLocation() async {
    _lastAction = _fetchWithLocation;
    setState(() {
      _status = _LoadStatus.loading;
      _errorMessage = null;
    });
    try {
      final hasPerm = await LocationService.requestPermission();
      if (!hasPerm) {
        _setError(
          "Izin lokasi ditolak. Aktifkan izin lokasi atau pilih kota dari daftar.",
        );
        return;
      }

      final pos = await LocationService.getCurrentPosition();
      final place = await LocationService.getPlacemark(
        pos.latitude,
        pos.longitude,
      );

      // Bersihkan nama lokasi agar lebih akurat buat API
      String cityName =
          place?.locality ?? place?.subAdministrativeArea ?? "Semarang";
      cityName = cityName
          .replaceAll(
            RegExp(r'Kecamatan|Kabupaten|Kota', caseSensitive: false),
            '',
          )
          .trim();

      await _fetchPrayerSchedule(cityName);
    } catch (e) {
      if (mounted) {
        _setError("Gagal mendapatkan lokasi. Pastikan GPS aktif lalu coba lagi.");
      }
    }
  }

  Future<void> _fetchPrayerSchedule(String cityName) async {
    _countdownTimer?.cancel();
    setState(() {
      _status = _LoadStatus.loading;
      _errorMessage = null;
      _selectedCityName = cityName;
      _prayerTimes = [];
      _weather = null;
      _nextPrayer = null;
    });

    _fetchWeather(cityName); // tidak di-await agar jadwal tidak tertunda

    try {
      final result = await PrayerService.fetchJadwalSholat(
        cityName,
        _selectedMonth.toString(),
        _selectedYear.toString(),
      );

      // Abaikan hasil lama jika user sudah memilih kota lain
      if (!mounted || _selectedCityName != cityName) return;

      if (result.isEmpty) {
        throw Exception("Data kosong");
      }

      setState(() {
        _prayerTimes = result;
        _status = _LoadStatus.success;
      });
      _startCountdown();
    } catch (e) {
      if (!mounted || _selectedCityName != cityName) return;
      _setError(
        "Gagal memuat jadwal untuk $cityName. Periksa koneksi internet atau coba kota lain.",
      );
    }
  }

  Future<void> _fetchWeather(String cityName) async {
    final data = await WeatherService.fetchWeather(cityName);
    // Cegah data cuaca kota lama muncul jika user sudah ganti kota
    if (mounted && _selectedCityName == cityName) {
      setState(() => _weather = data);
    }
  }

  void _setError(String msg) {
    _countdownTimer?.cancel();
    setState(() {
      _status = _LoadStatus.error;
      _errorMessage = msg;
    });
  }

  void _resetToIdle() {
    _countdownTimer?.cancel();
    setState(() {
      _status = _LoadStatus.idle;
      _selectedCityName = null;
      _prayerTimes = [];
      _filterDate = null;
      _weather = null;
      _nextPrayer = null;
    });
  }

  // ================================================================
  // [🔹] COUNTDOWN
  // ================================================================

  void _startCountdown() {
    _countdownTimer?.cancel();
    setState(_refreshNextPrayer);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_refreshNextPrayer);
    });
  }

  void _refreshNextPrayer() {
    _nextPrayer = _findNextPrayer(DateTime.now());
  }

  // Mencari waktu sholat berikutnya dari semua waktu hari ini.
  // Kalau semua sudah lewat, ambil waktu pertama (Subuh) besok.
  _NextPrayer? _findNextPrayer(DateTime now) {
    if (_prayerTimes.isEmpty) return null;
    if (now.year != _selectedYear || now.month != _selectedMonth) return null;

    final today = _dayData(now.day);
    if (today == null) return null;

    for (final t in _todayTimes(today, now)) {
      if (t.time.isAfter(now)) return t;
    }

    final tomorrowDate = DateTime(now.year, now.month, now.day + 1);
    if (tomorrowDate.month != _selectedMonth) return null;
    final tomorrow = _dayData(tomorrowDate.day);
    if (tomorrow == null) return null;

    final tomorrowTimes = _todayTimes(tomorrow, tomorrowDate);
    return tomorrowTimes.isEmpty ? null : tomorrowTimes.first;
  }

  // Ambil semua waktu sholat (sudah diberi nama) dari satu hari, urut waktu.
  List<_NextPrayer> _todayTimes(Map<String, dynamic> day, DateTime base) {
    final list = <_NextPrayer>[];
    day.forEach((key, value) {
      final label = _labelFor(key);
      if (label == null) return;
      final time = _parseTime(value, base);
      if (time == null) return;
      list.add(_NextPrayer(label, time));
    });
    list.sort((a, b) => a.time.compareTo(b.time));
    return list;
  }

  // Cocokkan nama kunci API dengan nama waktu sholat.
  // Imsyak, Shuruq, dan Dhuha sengaja tidak dimasukkan.
  String? _labelFor(String key) {
    final k = key.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
    if (k.contains('subuh') || k.contains('fajr')) return 'Subuh';
    if (k.contains('dzuhur') ||
        k.contains('zuhur') ||
        k.contains('dhuhur') ||
        k.contains('dhuhr')) {
      return 'Dzuhur';
    }
    if (k.contains('ashar') ||
        k.contains('asar') ||
        k.contains('asr') ||
        k.contains('ashr')) {
      return 'Ashar';
    }
    if (k.contains('maghrib')) return 'Maghrib';
    if (k.contains('isya') || k.contains('isha')) return 'Isya';
    return null;
  }

  // Ambil jadwal satu hari. Dicari dulu lewat tanggal di data
  // (misalnya "Rabu, 02 Desember 2026"), baru cadangan lewat urutan index.
  Map<String, dynamic>? _dayData(int day) {
    Map<String, dynamic> normalize(Map source) {
      final inner = source['jadwal'] is Map ? source['jadwal'] as Map : source;
      return {for (final e in inner.entries) e.key.toString(): e.value};
    }

    final dateRe = RegExp(r'(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})');
    for (final item in _prayerTimes) {
      if (item is! Map) continue;
      final text = item.values.map((v) => v.toString()).join(' | ');
      final m = dateRe.firstMatch(text);
      if (m == null) continue;
      final d = int.parse(m.group(1)!);
      final monthName = m.group(2)!.toLowerCase();
      final y = int.parse(m.group(3)!);
      final monthNum =
          _monthPrefix[monthName.length >= 3 ? monthName.substring(0, 3) : ''];
      if (d == day && monthNum == _selectedMonth && y == _selectedYear) {
        return normalize(item);
      }
    }

    // Cadangan: berdasarkan urutan index (index 0 = tanggal 1)
    final index = day - 1;
    if (index < 0 || index >= _prayerTimes.length) return null;
    final item = _prayerTimes[index];
    if (item is! Map) return null;
    return normalize(item);
  }

  // Terima "15:02", "15.02", "15:02:00", atau "15:02 WIB"
  DateTime? _parseTime(dynamic value, DateTime base) {
    if (value == null) return null;
    final match = RegExp(r'(\d{1,2})[:.](\d{2})').firstMatch(value.toString());
    if (match == null) return null;
    final h = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    return DateTime(base.year, base.month, base.day, h, m);
  }

  // ================================================================
  // [🔹] BUILD
  // ================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Text(
          _selectedCityName == null
              ? "Jadwal Sholat Dunia"
              : "🕌 ${_selectedCityName!}",
          style: const TextStyle(fontFamily: 'PoppinsSemiBold'),
        ),
        backgroundColor: Colors.amber,
        actions: [
          if (_status == _LoadStatus.success)
            IconButton(
              icon: const Icon(Icons.calendar_month),
              onPressed: _selectFilterDate,
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildCityPicker(),
            const SizedBox(height: 12),
            Expanded(child: _buildContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    switch (_status) {
      case _LoadStatus.idle:
        return _buildIdleState();
      case _LoadStatus.loading:
        return _buildLoadingState();
      case _LoadStatus.error:
        return _buildErrorState();
      case _LoadStatus.success:
        return _buildSuccessContent();
    }
  }

  Widget _buildCityPicker() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Pilih Kota",
            style: TextStyle(fontFamily: 'PoppinsBold', fontSize: 16),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            // key dipasang ulang saat kota berubah agar nilai dropdown ikut berubah
            key: ValueKey(_citySuggestions.contains(_selectedCityName)
                ? _selectedCityName
                : 'none'),
            isExpanded: true,
            initialValue: _citySuggestions.contains(_selectedCityName)
                ? _selectedCityName
                : null,
            hint: const Text("Pilih dari daftar kota"),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.location_city, color: Colors.amber),
              filled: true,
              fillColor: Colors.grey[100],
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            items: _citySuggestions
                .map(
                  (city) => DropdownMenuItem<String>(
                    value: city,
                    child: Text(city, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) _selectCity(value);
            },
          ),
          const SizedBox(height: 10),
          Autocomplete<String>(
            optionsBuilder: (TextEditingValue textEditingValue) {
              if (textEditingValue.text.isEmpty) {
                return const Iterable<String>.empty();
              }
              return _citySuggestions.where((String option) {
                return option.toLowerCase().contains(
                  textEditingValue.text.toLowerCase(),
                );
              });
            },
            onSelected: _selectCity,
            fieldViewBuilder:
                (context, controller, focusNode, onFieldSubmitted) {
                  return TextField(
                    controller: controller,
                    focusNode: focusNode,
                    onSubmitted: (val) {
                      if (val.trim().isNotEmpty) {
                        _selectCity(val.trim());
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Cari kota: Semarang, London, Tokyo...',
                      prefixIcon: const Icon(Icons.search, color: Colors.amber),
                      filled: true,
                      fillColor: Colors.grey[100],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  );
                },
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.amber,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
              side: const BorderSide(color: Colors.amber, width: 1.5),
            ),
            onPressed:
                _status == _LoadStatus.loading ? null : _fetchWithLocation,
            icon: const Icon(Icons.my_location),
            label: const Text(
              "Gunakan Lokasi Saat Ini",
              style: TextStyle(fontFamily: 'PoppinsSemiBold'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdleState() {
    return const Center(
      child: Text(
        "Pilih kota dari daftar atau gunakan lokasi saat ini untuk melihat jadwal sholat.",
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'PoppinsMedium',
          fontSize: 13,
          color: Colors.grey,
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: Colors.amber),
          SizedBox(height: 12),
          Text(
            "Memuat jadwal sholat...",
            style: TextStyle(fontFamily: 'PoppinsMedium', color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 56, color: Colors.redAccent),
          const SizedBox(height: 12),
          Text(
            _errorMessage ?? "Terjadi kesalahan.",
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: 'PoppinsMedium'),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.white,
            ),
            onPressed: () => _lastAction?.call(),
            icon: const Icon(Icons.refresh),
            label: const Text("Coba Lagi"),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessContent() {
    return Column(
      children: [
        _buildCountdownCard(),
        const SizedBox(height: 10),
        if (_weather != null) ...[
          WeatherCard(data: _weather!),
          const SizedBox(height: 10),
        ],
        _buildDateRangeSelector(),
        const SizedBox(height: 10),
        Expanded(
          child: PrayerScheduleView(
            prayerTimes: _prayerTimes,
            filterDate: _filterDate,
            onClearFilter: () => setState(() => _filterDate = null),
            onBack: _resetToIdle,
          ),
        ),
      ],
    );
  }

  Widget _buildCountdownCard() {
    final now = DateTime.now();
    final next = _nextPrayer;
    final isCurrentMonth =
        now.year == _selectedYear && now.month == _selectedMonth;

    String title = 'Countdown Sholat';
    String value = '--:--:--';
    String subtitle;

    if (!isCurrentMonth) {
      subtitle = 'Countdown hanya tersedia untuk bulan ini';
    } else if (next == null) {
      subtitle = 'Jadwal hari ini tidak ditemukan';
    } else {
      final remaining = next.time.difference(now);
      title = 'Menuju ${next.name}';
      value = _formatDuration(
        remaining.isNegative ? Duration.zero : remaining,
      );
      subtitle = 'Pukul ${_two(next.time.hour)}:${_two(next.time.minute)}';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: const Border(
          left: BorderSide(color: Colors.amber, width: 5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontFamily: 'PoppinsBold', fontSize: 15),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'PoppinsBold',
              fontSize: 28,
              color: Colors.amber,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(
              fontFamily: 'PoppinsMedium',
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateRangeSelector() {
    final months = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "Mei",
      "Jun",
      "Jul",
      "Agu",
      "Sep",
      "Okt",
      "Nov",
      "Des",
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Pilih Periode: $_selectedYear",
                style: const TextStyle(fontFamily: 'PoppinsBold'),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () {
                      setState(() => _selectedYear--);
                      _fetchPrayerSchedule(_selectedCityName!);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () {
                      setState(() => _selectedYear++);
                      _fetchPrayerSchedule(_selectedCityName!);
                    },
                  ),
                ],
              ),
            ],
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(12, (index) {
                final isSelected = _selectedMonth == (index + 1);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(months[index]),
                    selected: isSelected,
                    selectedColor: Colors.amber,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedMonth = index + 1);
                        _fetchPrayerSchedule(_selectedCityName!);
                      }
                    },
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}