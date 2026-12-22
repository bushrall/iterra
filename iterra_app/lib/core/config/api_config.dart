/// Where the app finds the Iterra backend.
///
/// Set the address at build time, without touching the code:
///
/// ```bash
/// # Android emulator, backend on the computer's port 8000 (default)
/// flutter run
/// # Android emulator, backend on port 8001 (the port used for the demo)
/// flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8001
/// # Physical phone on the same Wi-Fi: the computer's LAN address
/// flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8001
/// # Deployed backend (Render): HTTPS only. Use scripts/build_deployed_apk.ps1,
/// # which refuses emulator, LAN, localhost and plain-http addresses.
/// flutter build apk --dart-define=API_BASE_URL=https://YOUR-RENDER-SERVICE.onrender.com
/// ```
///
/// Every backend call (listings and photo uploads) reads [baseUrl], so this
/// one define switches the whole app. No credentials or secrets belong here:
/// the value ends up inside the app. The database and Cloudinary secrets stay
/// on the server.
abstract final class ApiConfig {
  /// Default address: the host machine as seen from the Android emulator.
  static const emulatorBaseUrl = 'http://10.0.2.2:8000';

  static const String _defined = String.fromEnvironment('API_BASE_URL');

  /// The configured base URL, without a trailing slash.
  static String get baseUrl => normalize(_defined.isEmpty ? emulatorBaseUrl : _defined);

  /// How long one request may take before it counts as a timeout. The
  /// listing calls retry a transient failure with 2× and 3× this value
  /// (see RetryPolicy.coldStart), for a sleeping Render free service.
  static const requestTimeout = Duration(seconds: 10);

  /// How long one photo upload may take (the backend forwards it to
  /// Cloudinary; a slow 3G connection needs more than [requestTimeout]).
  static const uploadTimeout = Duration(seconds: 90);

  static String normalize(String url) {
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }
}
