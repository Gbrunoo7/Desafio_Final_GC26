import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/main.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/services/location_service.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';
import 'package:itinerarios_personalizados/widgets/editorial_widgets.dart';
import 'package:itinerarios_personalizados/widgets/pulsing_mic_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Location extends LocationService {
  @override
  Future<LocationResult> getCurrentLocation() async => const LocationResult(
        point: LocationPoint(latitude: -30.03, longitude: -51.23),
        isFromGps: false,
        statusMessage: 'Localização de teste',
      );
  @override
  Stream<LocationPoint> watchPosition() => const Stream.empty();
}

void main() {
  for (final width in [360.0, 1440.0]) {
    testWidgets(
      'Home limpa em layout mobile (${width.toInt()} px) e rolês em Prefiro digitar',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(ItinerariosApp(
          apiServiceOverride:
              MockItineraryApiService(simulatedDelay: Duration.zero),
          locationService: _Location(),
        ));
        await tester.pumpAndSettle();

        expect(find.text('rolê começa'), findsOneWidget);
        expect(find.byType(PulsingMicButton), findsOneWidget);
        // Sem elementos de landing page nem imagem/mascote na Home.
        expect(find.byType(FestivalArtwork), findsNothing);
        expect(find.byType(PosterRibbon), findsNothing);
        expect(find.byType(PosterColophon), findsNothing);
        expect(find.textContaining('03 / ESCOLHA O SEU ROLÊ'), findsNothing);
        expect(find.textContaining('ITINERÁRIOS PERSONALIZADOS'), findsNothing);
        expect(tester.takeException(), isNull);

        if (width > 460) {
          final scaffoldBox = tester.getSize(find.byType(Scaffold));
          expect(scaffoldBox.width, ItinerariosApp.maxMobileViewportWidth);
        }

        await tester.ensureVisible(find.text('Prefiro digitar'));
        await tester.tap(find.text('Prefiro digitar'));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget);
        expect(find.text('Café & cultura'), findsOneWidget);
        expect(find.text('Ao ar livre'), findsOneWidget);
        expect(find.text('Sem gastar'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
