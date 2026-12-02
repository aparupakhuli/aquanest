import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

class Place {
  final String label;
  final double lat, lng;
  const Place(this.label, this.lat, this.lng);
}

/// Address search and reverse geocoding with OpenStreetMap's Nominatim.
///
/// Nominatim's usage policy: identify the app, at most ~1 request/second,
/// no search-as-you-type. Callers search only on submit or after a map tap.
/// https://operations.osmfoundation.org/policies/nominatim/
class GeocodingService {
  GeocodingService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const _host = 'nominatim.openstreetmap.org';
  // Browsers forbid setting User-Agent; they send Referer instead, which
  // Nominatim accepts for web apps.
  static final _headers = {
    'Accept-Language': 'en',
    if (!kIsWeb) 'User-Agent': 'AquaNest/1.0 (water purifier store app)',
  };

  Future<List<Place>> search(String query) async {
    if (query.trim().length < 3) return [];
    final res = await _client.get(
      Uri.https(_host, '/search', {
        'format': 'jsonv2',
        'q': query.trim(),
        'countrycodes': 'in',
        'limit': '5',
      }),
      headers: _headers,
    );
    _check(res);
    return [
      for (final r in jsonDecode(res.body) as List)
        Place(
          r['display_name'] as String,
          double.parse(r['lat'] as String),
          double.parse(r['lon'] as String),
        ),
    ];
  }

  /// Human-readable address for a point, or null if there's nothing there.
  Future<String?> reverse(double lat, double lng) async {
    final res = await _client.get(
      Uri.https(_host, '/reverse', {
        'format': 'jsonv2',
        'lat': '$lat',
        'lon': '$lng',
        'zoom': '18',
      }),
      headers: _headers,
    );
    _check(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return body['display_name'] as String?;
  }

  void _check(http.Response res) {
    if (res.statusCode != 200) {
      throw Exception('Address lookup failed (HTTP ${res.statusCode})');
    }
  }
}

/// Link that opens a delivery location on openstreetmap.org.
Uri osmLink(double lat, double lng) => Uri.https('www.openstreetmap.org', '/', {
  'mlat': '$lat',
  'mlon': '$lng',
}).replace(fragment: 'map=17/$lat/$lng');
