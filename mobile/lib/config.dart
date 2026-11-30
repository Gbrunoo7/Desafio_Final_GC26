class AppConfig {
  /// Endereço padrão do backend FastAPI.
  /// Com celular físico via USB, execute `adb reverse tcp:8000 tcp:8000`
  /// para que `http://127.0.0.1:8000` acesse diretamente o backend do computador.
  /// No emulador Android, use `--dart-define=API_BASE_URL=http://10.0.2.2:8000`.
  static const String defaultApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  static const bool defaultUseMock = bool.fromEnvironment(
    'USE_MOCK_API',
    defaultValue: false,
  );

  /// Coordenadas padrão (Centro de Porto Alegre) usadas apenas como fallback
  /// técnico quando o GPS está indisponível ou ao abrir o seletor manual.
  static const double defaultLatitude = -30.0308;
  static const double defaultLongitude = -51.2300;

  static const String osmUserAgentPackageName =
      'br.com.wangs.itinerarios_personalizados';

  /// Limites para exibir aviso de trajeto longo a pé no app (UX).
  static const double maxComfortableWalkLegKm = 2.5;
  static const double maxComfortableWalkTotalKm = 4.0;
  static const int maxComfortableWalkLegMinutes = 30;
}
