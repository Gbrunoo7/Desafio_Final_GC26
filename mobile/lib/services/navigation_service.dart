import 'package:url_launcher/url_launcher.dart';

class NavigationService {
  static Future<bool> openGoogleMaps({
    required double latitude,
    required double longitude,
    String? label,
  }) async {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '$latitude,$longitude',
    });
    return _launchExternal(uri);
  }

  static Future<bool> openWaze({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.https('waze.com', '/ul', {
      'll': '$latitude,$longitude',
      'navigate': 'yes',
    });
    return _launchExternal(uri);
  }

  /// Abre o WhatsApp (app ou web) com a mensagem pronta para escolher o contato.
  static Future<bool> shareOnWhatsApp(String text) {
    final uri = Uri(
      scheme: 'https',
      host: 'wa.me',
      path: '/',
      query: 'text=${Uri.encodeComponent(text)}',
    );
    return _launchExternal(uri);
  }

  static Future<bool> openExternalLink(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return _launchExternal(uri);
  }

  static Future<bool> _launchExternal(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}

