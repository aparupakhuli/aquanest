import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/geocoding_service.dart';

/// Result of picking a delivery point on the map.
typedef PickedLocation = ({String address, double lat, double lng});

/// Full-screen OpenStreetMap picker: search an address, use the device
/// location, or tap the map; returns the point and its address.
class MapPickerScreen extends StatefulWidget {
  final PickedLocation? initial;
  final GeocodingService? geocoder;
  const MapPickerScreen({super.key, this.initial, this.geocoder});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  static const _india = LatLng(20.5937, 78.9629);
  late final GeocodingService _geo = widget.geocoder ?? GeocodingService();
  final _map = MapController();
  final _search = TextEditingController();
  LatLng? _point;
  String? _address;
  bool _busy = false;
  List<Place> _results = [];

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i != null) {
      _point = LatLng(i.lat, i.lng);
      _address = i.address;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    setState(() => _busy = true);
    try {
      await task();
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _select(LatLng p, {String? address, double zoom = 17}) async {
    setState(() {
      _point = p;
      _address = address;
      _results = [];
    });
    _map.move(p, zoom);
    if (address == null) {
      await _run(() async {
        final a = await _geo.reverse(p.latitude, p.longitude);
        if (mounted && _point == p) setState(() => _address = a);
      });
    }
  }

  Future<void> _doSearch() => _run(() async {
    final r = await _geo.search(_search.text);
    if (!mounted) return;
    if (r.isEmpty) showToast(context, 'No matching address found');
    setState(() => _results = r);
  });

  Future<void> _useMyLocation() => _run(() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Turn on location services to use your location');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw Exception('Location permission was not granted');
    }
    final pos = await Geolocator.getCurrentPosition();
    await _select(LatLng(pos.latitude, pos.longitude));
  });

  @override
  Widget build(BuildContext context) {
    final point = _point;
    return Scaffold(
      appBar: AppBar(title: const Text('Delivery location')),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: point ?? _india,
              initialZoom: point == null ? 5 : 17,
              onTap: (_, p) => _select(p, zoom: _map.camera.zoom),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.aquanest.app',
              ),
              if (point != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: point,
                      width: 48,
                      height: 48,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_on,
                        size: 48,
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ),
              SimpleAttributionLayer.singleLink(
                text: '© OpenStreetMap contributors',
                onTap: () => launchUrl(
                  Uri.parse('https://www.openstreetmap.org/copyright'),
                ),
              ),
            ],
          ),
          Positioned(
            left: 16,
            right: 16,
            top: 12,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(16),
              color: context.palette.card,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _doSearch(),
                    decoration: InputDecoration(
                      fillColor: context.palette.card,
                      hintText: 'Search area, street or PIN code',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Search',
                        icon: const Icon(Icons.arrow_forward),
                        onPressed: _busy ? null : _doSearch,
                      ),
                    ),
                  ),
                  for (final r in _results)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.place_outlined),
                      title: Text(
                        r.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () =>
                          _select(LatLng(r.lat, r.lng), address: r.label),
                    ),
                ],
              ),
            ),
          ),
          if (_busy)
            const Positioned(
              top: 80,
              left: 0,
              right: 0,
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 120),
        child: FloatingActionButton.small(
          tooltip: 'Use my location',
          backgroundColor: context.palette.card,
          foregroundColor: context.palette.ink,
          onPressed: _busy ? null : _useMyLocation,
          child: const Icon(Icons.my_location),
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              point == null
                  ? 'Search, use your location, or tap the map'
                  : _address ?? 'Finding address…',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: point == null
                  ? null
                  : () => Navigator.pop<PickedLocation>(context, (
                      address: _address ?? '',
                      lat: point.latitude,
                      lng: point.longitude,
                    )),
              child: const Text('Use this location'),
            ),
          ],
        ),
      ),
    );
  }
}
