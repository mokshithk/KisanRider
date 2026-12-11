import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:frontend/widgets/crop_dropdown_field.dart';

void main() {
  setUp(() {
    CropOptionsRepository.clearCache();
  });

  test('dedupeAndSortCrops removes duplicates case-insensitively and sorts', () {
    final result = CropOptionsRepository.dedupeAndSortCrops([
      'Tomato',
      'tomato',
      ' Onion ',
      'Arecanut',
      '',
      null,
      'ONION',
    ]);

    expect(result, ['Arecanut', 'Onion', 'Tomato']);
  });

  test('fetchKarnatakaCrops falls back from 404 /mandi-crops/ to /mandi-rates/', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path.endsWith('/mandi-crops/')) {
        return http.Response('Not Found', 404);
      }
      return http.Response(
        jsonEncode({
          'status': 'success',
          'source': 'live',
          'rates': [
            {'district': 'Kolar', 'crop': 'Tomato', 'mandi': 'Kolar APMC'},
            {'district': 'Mysuru', 'crop': 'Tomato', 'mandi': 'Mysuru APMC'},
            {'district': 'Hassan', 'crop': 'Potato', 'mandi': 'Hassan APMC'},
          ],
        }),
        200,
      );
    });

    final crops = await CropOptionsRepository.fetchKarnatakaCrops(client: mockClient);
    expect(crops, ['Potato', 'Tomato']);
  });

  test('fetchKarnatakaCrops falls back to local Karnataka list when API throws', () async {
    final failingClient = MockClient((_) async => throw Exception('offline'));

    final crops = await CropOptionsRepository.fetchKarnatakaCrops(client: failingClient);
    expect(crops, containsAll(['Tomato', 'Arecanut', 'Ragi']));
    expect(crops.length, CropOptionsRepository.fallbackKarnatakaCrops.length);
  });

  testWidgets('CropDropdownField supports searching and only allows dropdown selection',
      (WidgetTester tester) async {
    final controller = TextEditingController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CropDropdownField(
            controller: controller,
            cropLoader: ({bool forceRefresh = false}) async => [
              'Tomato',
              'Tomato',
              'Onion',
              'Arecanut',
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tapping opens the searchable picker (readOnly prevents direct typing).
    await tester.tap(find.byType(TextFormField));
    await tester.pumpAndSettle();

    expect(find.text('Arecanut'), findsOneWidget);
    expect(find.text('Onion'), findsOneWidget);
    expect(find.text('Tomato'), findsOneWidget);

    // Filter via search box.
    await tester.enterText(find.byType(TextField).last, 'oni');
    await tester.pumpAndSettle();

    expect(find.text('Onion'), findsOneWidget);
    expect(find.text('Tomato'), findsNothing);

    // Search miss shows empty message with no manual entry fallback.
    await tester.enterText(find.byType(TextField).last, 'Dragonfruit');
    await tester.pumpAndSettle();
    expect(find.text('No matching crops found'), findsOneWidget);

    // Clear search and select Tomato.
    await tester.enterText(find.byType(TextField).last, 'tom');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tomato'));
    await tester.pumpAndSettle();

    expect(controller.text, 'Tomato');
  });
}
