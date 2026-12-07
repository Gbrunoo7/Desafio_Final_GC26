import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:itinerarios_personalizados/main.dart';
import 'package:itinerarios_personalizados/services/location_service.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';
import 'package:itinerarios_personalizados/models/place.dart';

class _Location extends LocationService {
  @override
  Future<LocationResult> getCurrentLocation() async => const LocationResult(
      point: LocationPoint(latitude: -30.03, longitude: -51.23),
      isFromGps: false,
      statusMessage: 'Centro');
  @override
  Stream<LocationPoint> watchPosition() => const Stream.empty();
}

void main() {
  for (final width in [390.0, 1280.0]) {
    testWidgets('Calendário pt-BR confirma, cancela e valida data em $width',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(ItinerariosApp(
          apiServiceOverride:
              MockItineraryApiService(simulatedDelay: Duration.zero),
          locationService: _Location()));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Me surpreenda'));
      await tester.tap(find.text('Me surpreenda'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Hoje'));
      await tester.pumpAndSettle();
      expect(
          find.descendant(
              of: find.byType(DatePickerDialog),
              matching: find.text('Data do passeio')),
          findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);
      expect(find.text('Select date'), findsNothing);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Hoje'), findsOneWidget);
      await tester.tap(find.text('Hoje'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
      final field = find.descendant(
          of: find.byType(DatePickerDialog), matching: find.byType(TextField));
      await tester.enterText(field, '01/01/2000');
      await tester.tap(find.text('Escolher data'));
      await tester.pumpAndSettle();
      expect(find.text('Escolha uma data entre hoje e os próximos 90 dias.'),
          findsOneWidget);
      final date = DateTime.now().add(const Duration(days: 1));
      await tester.enterText(field,
          '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}');
      await tester.tap(find.text('Escolher data'));
      await tester.pumpAndSettle();
      expect(find.text('Amanhã'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
