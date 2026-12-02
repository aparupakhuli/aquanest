import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:water_purifier_application/services/geocoding_service.dart';

void main() {
  test('search parses Nominatim results and scopes to India', () async {
    late Uri seen;
    final geo = GeocodingService(
      client: MockClient((req) async {
        seen = req.url;
        return http.Response(
          jsonEncode([
            {
              'display_name': 'Salt Lake, Kolkata',
              'lat': '22.58',
              'lon': '88.41',
            },
          ]),
          200,
        );
      }),
    );
    final r = await geo.search('  salt lake  ');
    expect(seen.host, 'nominatim.openstreetmap.org');
    expect(seen.path, '/search');
    expect(seen.queryParameters['q'], 'salt lake');
    expect(seen.queryParameters['countrycodes'], 'in');
    expect(r.single.label, 'Salt Lake, Kolkata');
    expect(r.single.lat, 22.58);
    expect(r.single.lng, 88.41);
  });

  test('search skips the network for very short queries', () async {
    var calls = 0;
    final geo = GeocodingService(
      client: MockClient((_) async {
        calls++;
        return http.Response('[]', 200);
      }),
    );
    expect(await geo.search('ab'), isEmpty);
    expect(calls, 0);
  });

  test('reverse returns the display name', () async {
    final geo = GeocodingService(
      client: MockClient((req) async {
        expect(req.url.path, '/reverse');
        expect(req.url.queryParameters['lat'], '22.5');
        return http.Response(jsonEncode({'display_name': 'Park Street'}), 200);
      }),
    );
    expect(await geo.reverse(22.5, 88.3), 'Park Street');
  });

  test('HTTP errors are reported', () async {
    final geo = GeocodingService(
      client: MockClient((_) async => http.Response('busy', 429)),
    );
    expect(geo.search('kolkata'), throwsA(isA<Exception>()));
  });

  test('osmLink points at the location', () {
    final u = osmLink(22.5, 88.3);
    expect(u.host, 'www.openstreetmap.org');
    expect(u.queryParameters['mlat'], '22.5');
    expect(u.fragment, 'map=17/22.5/88.3');
  });
}
