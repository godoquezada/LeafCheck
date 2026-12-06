import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/plant_info.dart';

/// Loads and indexes the bundled offline medicinal plant database.
class PlantDatabaseService {
  static const String databaseAssetPath = 'assets/data/plants_db.json';

  final Map<String, PlantInfo> _plantsById = {};
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;
  int get plantCount => _plantsById.length;
  List<PlantInfo> get allPlants => List.unmodifiable(_plantsById.values);

  /// Reads `assets/data/plants_db.json` into memory once.
  Future<void> load() async {
    if (_isLoaded) return;

    final rawJson = await rootBundle.loadString(databaseAssetPath);
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final plants = decoded['plants'] as List<dynamic>? ?? const [];

    _plantsById.clear();
    for (final entry in plants.whereType<Map<String, dynamic>>()) {
      final plant = PlantInfo.fromJson(entry);
      _plantsById[plant.id] = plant;
    }
    _isLoaded = true;
  }

  /// Returns the [PlantInfo] matching [id], or `null` if not found.
  PlantInfo? findById(String id) => _plantsById[id];
}
