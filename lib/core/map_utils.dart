import 'dart:convert';

import 'package:http/http.dart' as http;

const kTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
// samakan dengan applicationId di android/app/build.gradle
const kMapPackage = 'com.example.forum_komunitas_hobi';

const _headers = {
  'User-Agent': 'ForumKomunitasHobi/1.0 (tugas kuliah)',
  'Accept-Language': 'id',
};

class GeoResult {
  final String label; // nama lengkap dari Nominatim
  final double lat, lng;
  GeoResult({required this.label, required this.lat, required this.lng});
}

// ambil 3 bagian pertama alamat supaya tidak terlalu panjang
String shortAddress(String s) => s
    .split(',')
    .map((e) => e.trim())
    .where((e) => e.isNotEmpty)
    .take(3)
    .join(', ');

// cari tempat berdasarkan nama/alamat (khusus Indonesia)
Future<List<GeoResult>> searchPlaces(String q) async {
  final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
    'q': q,
    'format': 'jsonv2',
    'limit': '6',
    'countrycodes': 'id',
  });
  final res = await http
      .get(uri, headers: _headers)
      .timeout(const Duration(seconds: 10));
  if (res.statusCode != 200) throw 'Pencarian gagal (${res.statusCode})';
  final list = jsonDecode(res.body) as List;
  return list
      .map<GeoResult>(
        (m) => GeoResult(
          label: m['display_name'] as String,
          lat: double.parse(m['lat'] as String),
          lng: double.parse(m['lon'] as String),
        ),
      )
      .toList();
}

// koordinat -> alamat (dipakai saat user mengetuk peta)
Future<String?> reverseGeocode(double lat, double lng) async {
  final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
    'lat': '$lat',
    'lon': '$lng',
    'format': 'jsonv2',
    'zoom': '18',
  });
  try {
    final res = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    final m = jsonDecode(res.body) as Map<String, dynamic>;
    return m['display_name'] as String?;
  } catch (_) {
    return null;
  }
}
