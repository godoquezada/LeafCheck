import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:leafcheck/models/plant_info.dart';
import 'package:leafcheck/screens/result_screen.dart';
import 'package:leafcheck/services/plant_database_service.dart';
import 'package:material_ui/material_ui.dart';

Uint8List _samplePngBytes() {
  final image = img.Image(width: 96, height: 96);
  for (var y = 0; y < 96; y++) {
    for (var x = 0; x < 96; x++) {
      image.setPixelRgb(x, y, 40, 120, 60);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlantDatabaseService lookup & toxicity flags', () {
    test('loads database entries and identifies toxic vs non-toxic plants',
        () async {
      final db = PlantDatabaseService();
      await db.load();

      expect(db.isLoaded, isTrue);
      expect(db.plantCount, 17);

      final toxicPlants = db.allPlants.where((p) => p.isToxic).toList();
      expect(
        toxicPlants,
        isNotEmpty,
        reason:
            'Expected at least one plant with is_toxic == true in plants_db.json',
      );
      for (final plant in toxicPlants) {
        expect(
          plant.toxicityNote.trim(),
          isNotEmpty,
          reason:
              'Toxic plant ${plant.id} should have a non-empty toxicityNote',
        );
      }

      // Rejection IDs should not be treated as medicinal species with references.
      final nonTarget = db.findById('32_non_target_leaf');
      final notALeaf = db.findById('34_not_a_leaf');
      expect(nonTarget, isNotNull);
      expect(notALeaf, isNotNull);
      expect(nonTarget!.referenceLinks, isEmpty);
      expect(notALeaf!.referenceLinks, isEmpty);
    });
  });

  group('ResultScreen rejection & toxicity states', () {
    testWidgets('shows distinct guidance for nonTargetLeaf and notALeaf',
        (WidgetTester tester) async {
      final imageBytes = _samplePngBytes();

      await tester.pumpWidget(
        MaterialApp(
          home: ResultScreen(
            imageBytes: imageBytes,
            outcome: ClassificationOutcome.unrecognized(
              predictedClassId: '32_non_target_leaf',
              confidence: 0.88,
              reason: RejectionReason.nonTargetLeaf,
            ),
          ),
        ),
      );
      expect(find.text('Leaf Not Recognized'), findsOneWidget);
      expect(
        find.text(
          'Outside the 15 supported medicinal herbs. Check the Library for supported species.',
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultScreen(
            imageBytes: imageBytes,
            outcome: ClassificationOutcome.unrecognized(
              predictedClassId: '34_not_a_leaf',
              confidence: 0.92,
              reason: RejectionReason.notALeaf,
            ),
          ),
        ),
      );
      expect(find.text('Leaf Not Recognized'), findsOneWidget);
      expect(
        find.text(
          'No clear leaf detected. Frame a leaf clearly and try again.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'keeps the result summary badges-only and opens full profile details',
        (WidgetTester tester) async {
      final imageBytes = _samplePngBytes();
      const toxicEntry = PlantInfo(
        id: '12_GS',
        commonName: 'Test Toxic Leaf',
        scientificName: 'Testus toxicus',
        isHerbal: true,
        isEdible: false,
        isToxic: true,
        toxicityNote: 'Caution: toxic if ingested.',
        description: 'Sample description for unit testing.',
        referenceLinks: [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultScreen(
            imageBytes: imageBytes,
            outcome: ClassificationOutcome.recognized(
              predictedClassId: toxicEntry.id,
              confidence: 0.94,
              plant: toxicEntry,
            ),
          ),
        ),
      );

      expect(find.text('Test Toxic Leaf'), findsOneWidget);
      expect(find.text('Toxic / Caution'), findsOneWidget);
      expect(find.text('Caution: toxic if ingested.'), findsNothing);
      expect(find.text('View Plant Profile'), findsOneWidget);

      await tester.ensureVisible(find.text('View Plant Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Plant Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Caution: toxic if ingested.'), findsOneWidget);
      expect(find.text('Toxicity & Safety Note'), findsOneWidget);

      await tester.ensureVisible(find.text('Leaf & Plant Profile'));
      await tester.tap(find.text('Leaf & Plant Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Sample description for unit testing.'), findsOneWidget);
    });
  });
}