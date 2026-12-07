import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/screens/itinerary_screen.dart';
import 'package:itinerarios_personalizados/services/feedback_service.dart';
import 'package:itinerarios_personalizados/services/location_service.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';
import 'package:itinerarios_personalizados/theme/app_theme.dart';
import 'package:itinerarios_personalizados/widgets/itinerary_map_view.dart';
import 'package:itinerarios_personalizados/widgets/summary_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Location extends LocationService {
  @override
  Stream<LocationPoint> watchPosition() => const Stream.empty();
}

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'Mapa abre primeiro e a alternância Lista mostra o resumo em $width',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final api = MockItineraryApiService(simulatedDelay: Duration.zero);
        const point = LocationPoint(latitude: -30.03, longitude: -51.23);
        const request =
            ItineraryRequest(location: point, date: '2026-12-03', maxStops: 3);
        final route = await api.createItinerary(request);
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.build(),
          home: ItineraryScreen(
            initialItinerary: route,
            originalRequest: request,
            userLocation: point,
            apiService: api,
            feedbackService: FeedbackService(),
            locationService: _Location(),
          ),
        ));
        await tester.pumpAndSettle();

        // Primeira tela ao gerar o itinerário deve ser o Mapa.
        expect(find.byType(ItineraryMapView), findsOneWidget);
        expect(find.byType(SummaryBanner), findsNothing);
        // Sem o botão "Ver resumo": ele repetia a alternância Mapa | Lista.
        expect(find.text('Ver resumo'), findsNothing);

        await tester.tap(find.text('Lista'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.byType(SummaryBanner), 300,
            scrollable: find
                .descendant(
                  of: find.byKey(const PageStorageKey('itinerary-summary')),
                  matching: find.byType(Scrollable),
                )
                .first);
        expect(find.byType(SummaryBanner), findsOneWidget);

        await tester.tap(find.text('Mapa'));
        await tester.pumpAndSettle();
        expect(find.byType(ItineraryMapView), findsOneWidget);
        expect(find.byType(SummaryBanner), findsNothing);
      },
    );
  }
}
