import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:leafcheck/main.dart';
import 'package:leafcheck/models/plant_info.dart';
import 'package:leafcheck/screens/result_screen.dart';
import 'package:leafcheck/services/image_preprocessor.dart';
import 'package:leafcheck/services/plant_database_service.dart';
import 'package:material_ui/material_ui.dart';

Uint8List _createTestPngBytes({
  int width = 320,
  int height = 240,
  int centerR = 255,
  int centerG = 128,
  int centerB = 0,
}) {
  final image = img.Image(width: width, height: height);
  // Fill outer border black and centered 240x240 square with target color.
  final cropSize = width < height ? width : height;
  final startX = (width - cropSize) ~/ 2;
  final startY = (height - cropSize) ~/ 2;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final inCenter = x >= startX &&
          x < startX + cropSize &&
          y >= startY &&
          y < startY + cropSize;
      if (inCenter) {
        image.setPixelRgb(x, y, centerR, centerG, centerB);
      } else {
        image.setPixelRgb(x, y, 0, 0, 0);
      }
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ImagePreprocessor', () {
    test('detects NHWC and NCHW tensor layouts dynamically', () {
      expect(
        ImagePreprocessor.detectLayout([1, 224, 224, 3]),
        TensorLayout.nhwc,
      );
      expect(
        ImagePreprocessor.detectLayout([1, 3, 224, 224]),
        TensorLayout.nchw,
      );
      expect(
        () => ImagePreprocessor.detectLayout([1, 128, 128, 3]),
        throwsArgumentError,
      );
    });

    test('center-crops, resizes to 224x224, and normalizes NHWC & NCHW', () {
      final pngBytes = _createTestPngBytes(
        width: 400,
        height: 200,
        centerR: 255,
        centerG: 0,
        centerB: 0,
      );

      final nhwc =
          ImagePreprocessor.preprocessImageBytes(pngBytes, [1, 224, 224, 3]);
      final nchw =
          ImagePreprocessor.preprocessImageBytes(pngBytes, [1, 3, 224, 224]);

      expect(nhwc.layout, TensorLayout.nhwc);
      expect(nchw.layout, TensorLayout.nchw);
      expect(nhwc.floatBuffer.length, 224 * 224 * 3);
      expect(nchw.floatBuffer.length, 224 * 224 * 3);

      final expectedR = (1.0 - 0.485) / 0.229;
      final expectedG = (0.0 - 0.456) / 0.224;
      final expectedB = (0.0 - 0.406) / 0.225;

      // NHWC first pixel: [R, G, B]
      expect(nhwc.floatBuffer[0], closeTo(expectedR, 1e-4));
      expect(nhwc.floatBuffer[1], closeTo(expectedG, 1e-4));
      expect(nhwc.floatBuffer[2], closeTo(expectedB, 1e-4));

      // NCHW first pixel across planar channels
      const planeSize = 224 * 224;
      expect(nchw.floatBuffer[0], closeTo(expectedR, 1e-4));
      expect(nchw.floatBuffer[planeSize], closeTo(expectedG, 1e-4));
      expect(nchw.floatBuffer[2 * planeSize], closeTo(expectedB, 1e-4));
    });

    test('applies softmax only when raw outputs are logits', () {
      final alreadyProbs = [0.1, 0.7, 0.2];
      expect(
        ImagePreprocessor.ensureProbabilities(alreadyProbs),
        orderedEquals(alreadyProbs),
      );

      final logits = [2.0, 1.0, 0.1];
      final probs = ImagePreprocessor.ensureProbabilities(logits);
      final sum = probs.reduce((a, b) => a + b);
      expect(sum, closeTo(1.0, 1e-6));
      expect(probs[0], greaterThan(probs[1]));
      expect(probs[1], greaterThan(probs[2]));
    });
  });

  group('Offline assets integrity', () {
    test('class_mapping.json maps 15 species + 2 rejection classes to DB',
        () async {
      final db = PlantDatabaseService();
      await db.load();
      expect(db.plantCount, 17);

      final mappingRaw =
          await rootBundle.loadString('assets/data/class_mapping.json');
      final mappingList = jsonDecode(mappingRaw) as List<dynamic>;
      expect(mappingList.length, 17);

      final byIdx = <int, Map<String, dynamic>>{
        for (final item in mappingList)
          if (item is Map<String, dynamic>) item['class_idx'] as int: item,
      };

      expect(byIdx[15]?['folder'], '32_non_target_leaf');
      expect(byIdx[16]?['folder'], '34_not_a_leaf');

      for (var i = 0; i < 15; i++) {
        final folder = byIdx[i]?['folder'] as String?;
        expect(folder, isNotNull, reason: 'Missing mapping for class_idx $i');
        final plant = db.findById(folder!);
        expect(plant, isNotNull, reason: 'Missing plants_db entry for $folder');
        expect(plant!.referenceLinks, isNotEmpty);
      }
    });
  });

  group('LeafCheck UI', () {
    testWidgets('renders ScannerScreen without hardware camera',
        (WidgetTester tester) async {
      await tester.pumpWidget(const LeafCheckApp(enableCamera: false));
      await tester.pump();
      expect(find.text('LeafCheck'), findsOneWidget);
      expect(find.byTooltip('Pick from gallery'), findsOneWidget);
    });

    testWidgets('renders ResultScreen recognized and unrecognized states',
        (WidgetTester tester) async {
      final dummyImage = _createTestPngBytes(width: 64, height: 64);

      const toxicPlant = PlantInfo(
        id: '15_chichirica',
        commonName: 'Chichirica',
        scientificName: 'Catharanthus roseus (L.) G.Don',
        isHerbal: true,
        isEdible: false,
        isToxic: true,
        toxicityNote: 'Toxic if ingested.',
        description: 'Glossy dark-green opposite leaves.',
        referenceLinks: [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ResultScreen(
            imageBytes: dummyImage,
            outcome: ClassificationOutcome.recognized(
              predictedClassId: toxicPlant.id,
              confidence: 0.91,
              plant: toxicPlant,
            ),
          ),
        ),
      );
      expect(find.text('Chichirica'), findsOneWidget);
      expect(find.text('Herbal'), findsOneWidget);
      expect(find.text('Not Edible'), findsOneWidget);
      expect(find.text('Toxic / Caution'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: ResultScreen(
            imageBytes: dummyImage,
            outcome: ClassificationOutcome.unrecognized(
              predictedClassId: '32_non_target_leaf',
              confidence: 0.85,
              reason: RejectionReason.nonTargetLeaf,
            ),
          ),
        ),
      );
      expect(find.text('Leaf Not Recognized'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });
  });
}
