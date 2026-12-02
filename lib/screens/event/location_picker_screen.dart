import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/map_utils.dart';

class PickedLocation {
  final double lat, lng;
  final String address;
  PickedLocation({required this.lat, required this.lng, required this.address});
}

// titik awal peta (perkiraan sekitar UNP Air Tawar, sesuai contoh event di
// desain). Ubah kalau mau mulai dari tempat lain.
const _defaultCenter = LatLng(-0.9033, 100.3498);

class LocationPickerScreen extends StatefulWidget {
  final double? initialLat, initialLng;
  final String? initialAddress;
  final bool readOnly; // true = hanya melihat lokasi, tidak bisa mengubah
  const LocationPickerScreen({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialAddress,
    this.readOnly = false,
  });

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final _map = MapController();
  final _search = TextEditingController();
  LatLng? _picked;
  String _address = '';
  List<GeoResult> _results = [];
  bool _searching = false;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLat != null && widget.initialLng != null) {
      _picked = LatLng(widget.initialLat!, widget.initialLng!);
      _address = widget.initialAddress ?? '';
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ketuk peta -> tandai titik, lalu cari alamatnya
  Future<void> _onTap(LatLng p) async {
    setState(() {
      _picked = p;
      _results = [];
      _address = '';
      _resolving = true;
    });
    final a = await reverseGeocode(p.latitude, p.longitude);
    if (!mounted || _picked != p) return; // abaikan hasil yang sudah usang
    setState(() {
      _address = a != null
          ? shortAddress(a)
          : 'Titik ${p.latitude.toStringAsFixed(5)}, '
                '${p.longitude.toStringAsFixed(5)}';
      _resolving = false;
    });
  }

  // pencarian hanya jalan saat user menekan enter/tombol cari
  // (kebijakan Nominatim: jangan kirim request di tiap huruf)
  Future<void> _doSearch() async {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    try {
      final r = await searchPlaces(q);
      if (!mounted) return;
      setState(() {
        _results = r;
        _searching = false;
      });
      if (r.isEmpty) _snack('Lokasi tidak ditemukan');
    } catch (e) {
      if (mounted) {
        setState(() => _searching = false);
        _snack('Gagal mencari: $e');
      }
    }
  }

  void _selectResult(GeoResult r) {
    final p = LatLng(r.lat, r.lng);
    setState(() {
      _picked = p;
      _address = shortAddress(r.label);
      _results = [];
    });
    _map.move(p, 16);
  }

  @override
  Widget build(BuildContext context) {
    final readOnly = widget.readOnly;

    final String info;
    if (readOnly) {
      info = _address.isNotEmpty ? _address : 'Lokasi event';
    } else if (_picked == null) {
      info = 'Ketuk peta untuk menandai lokasi, atau cari tempat di atas';
    } else if (_resolving) {
      info = 'Mencari alamat...';
    } else {
      info = _address;
    }

    return Scaffold(
      appBar: AppBar(title: Text(readOnly ? 'Lokasi Event' : 'Pilih Lokasi')),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _picked ?? _defaultCenter,
              initialZoom: _picked != null ? 16 : 14,
              // rotasi dimatikan supaya peta tidak berputar tidak sengaja
              interactionOptions: const InteractionOptions(
                flags:
                    InteractiveFlag.drag |
                    InteractiveFlag.pinchZoom |
                    InteractiveFlag.doubleTapZoom |
                    InteractiveFlag.scrollWheelZoom,
              ),
              onTap: readOnly ? null : (_, p) => _onTap(p),
            ),
            children: [
              TileLayer(
                urlTemplate: kTileUrl,
                userAgentPackageName: kMapPackage,
              ),
              if (_picked != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _picked!,
                      width: 48,
                      height: 48,
                      // ujung pin tepat di titik koordinat
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_on,
                        size: 44,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (!readOnly)
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Column(
                children: [
                  Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(30),
                    child: TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _doSearch(),
                      decoration: InputDecoration(
                        hintText: 'Cari tempat atau alamat',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searching
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : IconButton(
                                icon: const Icon(Icons.arrow_forward),
                                onPressed: _doSearch,
                              ),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  if (_results.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      constraints: const BoxConstraints(maxHeight: 260),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 6),
                        ],
                      ),
                      child: ListView(
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        children: [
                          for (final r in _results)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.place_outlined),
                              title: Text(
                                r.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => _selectResult(r),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: SafeArea(
              child: Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(16),
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.place, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              info,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!readOnly) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: (_picked == null || _resolving)
                                ? null
                                : () => Navigator.pop(
                                    context,
                                    PickedLocation(
                                      lat: _picked!.latitude,
                                      lng: _picked!.longitude,
                                      address: _address,
                                    ),
                                  ),
                            child: const Text('Pakai lokasi ini'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      // atribusi wajib dari OpenStreetMap
                      const Text(
                        'Peta © OpenStreetMap contributors',
                        style: TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
