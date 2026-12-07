import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home_screen.dart';
import 'services/api_service.dart';
import 'services/feedback_service.dart';
import 'services/location_service.dart';
import 'services/voice_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ItinerariosApp());
}

class ItinerariosApp extends StatelessWidget {
  const ItinerariosApp({
    super.key,
    this.apiServiceOverride,
    this.feedbackService,
    this.locationService,
    this.voiceService,
  });

  /// Largura máxima de celular aplicada também na Web/desktop para manter
  /// responsividade estritamente mobile.
  static const double maxMobileViewportWidth = 430.0;

  final ItineraryApiService? apiServiceOverride;
  final FeedbackService? feedbackService;
  final LocationService? locationService;
  final VoiceService? voiceService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Itinerários Personalizados',
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 460) return child;
            final mq = MediaQuery.of(context);
            return ColoredBox(
              color: const Color(0xFFEAE5DC),
              child: Center(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border.symmetric(
                      vertical: BorderSide(color: AppTheme.primary, width: 2),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x22000000),
                        blurRadius: 24,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: SizedBox(
                      width: maxMobileViewportWidth,
                      height: constraints.maxHeight,
                      child: ClipRect(
                        child: MediaQuery(
                          data: mq.copyWith(
                            size: Size(
                              maxMobileViewportWidth,
                              constraints.maxHeight,
                            ),
                          ),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
      home: HomeScreen(
        apiServiceOverride: apiServiceOverride,
        feedbackService: feedbackService,
        locationService: locationService,
        voiceService: voiceService,
      ),
    );
  }
}
