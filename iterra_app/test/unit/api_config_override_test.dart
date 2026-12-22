// Checks that --dart-define=API_BASE_URL reaches ApiConfig.baseUrl, the one
// address every backend call uses.
//
// Without a define this checks the emulator default. To check an override:
//   flutter test test/unit/api_config_override_test.dart \
//     --dart-define=API_BASE_URL=https://iterra-api.onrender.com/ \
//     --dart-define=EXPECTED_API_BASE_URL=https://iterra-api.onrender.com
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iterra/core/config/api_config.dart';
import 'package:iterra/data/remote/listing_api_service.dart';

const _defined = String.fromEnvironment('API_BASE_URL');
const _expected = String.fromEnvironment('EXPECTED_API_BASE_URL');

void main() {
  test('ApiConfig.baseUrl follows --dart-define=API_BASE_URL (emulator default otherwise)', () {
    if (_defined.isEmpty) {
      expect(ApiConfig.baseUrl, ApiConfig.emulatorBaseUrl);
    } else {
      expect(ApiConfig.baseUrl, _expected.isEmpty ? ApiConfig.normalize(_defined) : _expected);
      expect(ApiConfig.baseUrl.endsWith('/'), isFalse);
    }
  });

  test('the listing service without an explicit URL calls ApiConfig.baseUrl', () async {
    Uri? seen;
    final api = HttpListingApiService(
      client: MockClient((r) async {
        seen = r.url;
        return http.Response('{"items":[],"count":0,"total":0}', 200, headers: {'content-type': 'application/json'});
      }),
    );
    await api.fetchListings();
    expect(seen.toString(), startsWith('${ApiConfig.baseUrl}/listings'));
  });
}
