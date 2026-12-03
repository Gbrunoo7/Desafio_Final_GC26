import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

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

  final ItineraryApiService? apiServiceOverride;
  final FeedbackService? feedbackService;
  final LocationService? locationService;
  final VoiceService? voiceService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Itinerários Personalizados',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      builder: (context, child) {
        if (!kIsWeb || child == null) return child ?? const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 540) return child;
            return ColoredBox(
              color: const Color(0xFFE6ECEF),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x1F000000),
                          blurRadius: 28,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRect(child: child),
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
