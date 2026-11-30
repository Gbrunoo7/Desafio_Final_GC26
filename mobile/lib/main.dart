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
      home: HomeScreen(
        apiServiceOverride: apiServiceOverride,
        feedbackService: feedbackService,
        locationService: locationService,
        voiceService: voiceService,
      ),
    );
  }
}
