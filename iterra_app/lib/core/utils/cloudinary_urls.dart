/// Delivery URLs of photos stored on Cloudinary.
abstract final class CloudinaryUrls {
  static const _marker = '/image/upload/';

  /// [url] resized for display: automatic format and quality, at most
  /// [width] pixels wide (smaller files on mobile data). Other URLs are
  /// returned unchanged.
  static String display(String url, {int width = 1080}) {
    if (!url.startsWith('https://res.cloudinary.com/')) return url;
    final at = url.indexOf(_marker);
    if (at < 0) return url;
    final rest = url.substring(at + _marker.length);
    // Already transformed: leave it.
    if (rest.startsWith('f_') || rest.startsWith('c_') || rest.startsWith('w_') || rest.startsWith('q_')) return url;
    return '${url.substring(0, at + _marker.length)}f_auto,q_auto,c_limit,w_$width/$rest';
  }
}
