import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/plant_info.dart';
import 'image_preprocessor.dart';
import 'plant_database_service.dart';

typedef ClassIndexMap = Map<int, String>;

/// Runs stateless on-device EfficientNet-Lite0 classification using an
/// [IsolateInterpreter] so inference never blocks the UI thread.
class LeafClassifierService {
  LeafClassifierService({PlantDatabaseService? databaseService})
      : _databaseService = databaseService ?? PlantDatabaseService();

  static const String modelAssetPath =
      'assets/models/leafcheck_efficientnet_lite0.tflite';
  static const String classMappingAssetPath =
      'assets/data/class_mapping.json';

  static const String nonTargetLeafClassId = '32_non_target_leaf';
  static const String notALeafClassId = '34_not_a_leaf';
  static const double confidenceThreshold = 0.70;

  final PlantDatabaseService _databaseService;

  Interpreter? _interpreter;
  IsolateInterpreter? _isolateInterpreter;
  ClassIndexMap _indexToClassId = const {};
  List<int> _inputShape = const [];
  int _numOutputClasses = 0;
  bool _isInitialized = false;
  bool _isClassifying = false;
  String? _loadError;

  bool get isReady =>
      _isInitialized &&
      _interpreter != null &&
      _isolateInterpreter != null &&
      _loadError == null;

  bool get isClassifying => _isClassifying;
  String? get loadError => _loadError;
  PlantDatabaseService get database => _databaseService;

  /// Initializes the offline plant database, class index mapping, and
  /// TFLite [IsolateInterpreter]. Missing `.tflite` files are captured cleanly
  /// in [loadError] rather than crashing startup.
  Future<void> initialize() async {
    if (_isInitialized && _loadError == null) return;

    _loadError = null;
    try {
      await _databaseService.load();
      _indexToClassId = await _loadClassMapping();

      final interpreter = await Interpreter.fromAsset(modelAssetPath);
      final inputShape = interpreter.getInputTensor(0).shape;
      final outputShape = interpreter.getOutputTensor(0).shape;

      // Validate input shape immediately (NHWC or NCHW).
      ImagePreprocessor.detectLayout(inputShape);
      if (outputShape.isEmpty) {
        interpreter.close();
        throw StateError('Model output tensor shape is empty.');
      }

      final isolateInterpreter =
          await IsolateInterpreter.create(address: interpreter.address);

      _interpreter = interpreter;
      _isolateInterpreter = isolateInterpreter;
      _inputShape = inputShape;
      _numOutputClasses = outputShape.last;
      _isInitialized = true;
    } catch (error) {
      _loadError = _formatInitError(error);
      _isInitialized = false;
    }
  }

  /// Classifies raw encoded image bytes (JPEG/PNG) captured from the camera or
  /// picked from the gallery, applying the 0.70 confidence & rejection rules.
  Future<ClassificationOutcome> classifyImageBytes(Uint8List imageBytes) async {
    if (!isReady) {
      throw StateError(
        _loadError ?? 'LeafCheck model is not initialized yet.',
      );
    }
    if (_isClassifying) {
      throw StateError('A classification is already in progress.');
    }

    _isClassifying = true;
    try {
      final inputShape = List<int>.from(_inputShape, growable: false);
      final tensorBytes = await Isolate.run(
        () => ImagePreprocessor.preprocessImageBytes(imageBytes, inputShape)
            .tensorBytes,
      );

      final outputBuffer = [
        List<double>.filled(_numOutputClasses, 0.0),
      ];

      await _isolateInterpreter!.run(tensorBytes, outputBuffer);

      final probabilities =
          ImagePreprocessor.ensureProbabilities(outputBuffer.first);
      if (probabilities.isEmpty) {
        return ClassificationOutcome.unrecognized(
          predictedClassId: notALeafClassId,
          confidence: 0.0,
          reason: RejectionReason.lowConfidence,
        );
      }

      var bestIndex = 0;
      var bestScore = probabilities[0];
      for (var i = 1; i < probabilities.length; i++) {
        if (probabilities[i] > bestScore) {
          bestScore = probabilities[i];
          bestIndex = i;
        }
      }

      final predictedClassId =
          _indexToClassId[bestIndex] ?? nonTargetLeafClassId;

      if (predictedClassId == nonTargetLeafClassId) {
        return ClassificationOutcome.unrecognized(
          predictedClassId: predictedClassId,
          confidence: bestScore,
          reason: RejectionReason.nonTargetLeaf,
        );
      }

      if (predictedClassId == notALeafClassId) {
        return ClassificationOutcome.unrecognized(
          predictedClassId: predictedClassId,
          confidence: bestScore,
          reason: RejectionReason.notALeaf,
        );
      }

      if (bestScore < confidenceThreshold) {
        return ClassificationOutcome.unrecognized(
          predictedClassId: predictedClassId,
          confidence: bestScore,
          reason: RejectionReason.lowConfidence,
        );
      }

      final plant = _databaseService.findById(predictedClassId);
      if (plant == null) {
        return ClassificationOutcome.unrecognized(
          predictedClassId: predictedClassId,
          confidence: bestScore,
          reason: RejectionReason.nonTargetLeaf,
        );
      }

      return ClassificationOutcome.recognized(
        predictedClassId: predictedClassId,
        confidence: bestScore,
        plant: plant,
      );
    } finally {
      _isClassifying = false;
    }
  }

  Future<ClassIndexMap> _loadClassMapping() async {
    final raw = await rootBundle.loadString(classMappingAssetPath);
    final decoded = jsonDecode(raw) as List<dynamic>;
    final mapping = <int, String>{};

    for (final item in decoded) {
      if (item is Map<String, dynamic>) {
        final idx = item['class_idx'] as int?;
        final folder = item['folder'] as String?;
        if (idx != null && folder != null && folder.isNotEmpty) {
          mapping[idx] = folder;
        }
      }
    }
    return mapping;
  }

  String _formatInitError(Object error) {
    final message = error.toString();
    if (message.contains('Unable to load asset') ||
        message.contains(modelAssetPath)) {
      return 'Offline model not found at $modelAssetPath. '
          'Export or place your trained .tflite file there and rebuild.';
    }
    return 'Failed to load offline TFLite model: $message';
  }

  Future<void> dispose() async {
    await _isolateInterpreter?.close();
    _isolateInterpreter = null;
    _interpreter?.close();
    _interpreter = null;
    _isInitialized = false;
  }
}