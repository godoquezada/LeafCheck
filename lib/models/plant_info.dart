/// Metadata for a medicinal plant or non-medicinal/rejection class in LeafCheck.
class PlantInfo {
  const PlantInfo({
    required this.id,
    required this.commonName,
    required this.scientificName,
    required this.isHerbal,
    required this.isEdible,
    required this.isToxic,
    required this.toxicityNote,
    required this.description,
    required this.referenceLinks,
    this.referenceImageAsset,
    this.benefits = const [],
    this.herbalReason = '',
    this.edibleReason = '',
    this.toxicityReason = '',
  });

  final String id;
  final String commonName;
  final String scientificName;
  final bool isHerbal;
  final bool isEdible;
  final bool isToxic;
  final String toxicityNote;
  final String description;
  final List<String> referenceLinks;

  /// Optional explicit asset path for a reference leaf photo.
  /// If null, [effectiveReferenceAsset] falls back to `assets/images/plants/$id.jpg`.
  final String? referenceImageAsset;

  /// Well-known traditional or general uses/benefits for this species.
  final List<String> benefits;

  /// Explanations for why the species carries Herbal, Edible, or Toxicity labels.
  final String herbalReason;
  final String edibleReason;
  final String toxicityReason;

  String get effectiveReferenceAsset {
    final explicit = referenceImageAsset?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      return explicit;
    }
    return 'assets/images/plants/$id.jpg';
  }

  factory PlantInfo.fromJson(Map<String, dynamic> json) {
    final rawLinks = json['reference_links'] ?? json['referenceLinks'];
    final links = rawLinks is List
        ? rawLinks.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];

    final rawBenefits = json['benefits'];
    final parsedBenefits = rawBenefits is List
        ? rawBenefits.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : (rawBenefits is String && rawBenefits.trim().isNotEmpty
            ? [rawBenefits.trim()]
            : const <String>[]);

    return PlantInfo(
      id: (json['id'] ?? '').toString(),
      commonName: (json['common_name'] ?? json['commonName'] ?? '').toString(),
      scientificName:
          (json['scientific_name'] ?? json['scientificName'] ?? '').toString(),
      isHerbal: (json['is_herbal'] ?? json['isHerbal'] ?? false) == true,
      isEdible: (json['is_edible'] ?? json['isEdible'] ?? false) == true,
      isToxic: (json['is_toxic'] ?? json['isToxic'] ?? false) == true,
      toxicityNote:
          (json['toxicity_note'] ?? json['toxicityNote'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      referenceLinks: links,
      referenceImageAsset:
          (json['reference_image_asset'] ?? json['referenceImageAsset'])
              ?.toString(),
      benefits: parsedBenefits,
      herbalReason:
          (json['herbal_reason'] ?? json['herbalReason'] ?? '').toString(),
      edibleReason:
          (json['edible_reason'] ?? json['edibleReason'] ?? '').toString(),
      toxicityReason:
          (json['toxicity_reason'] ?? json['toxicityReason'] ?? '').toString(),
    );
  }
}

enum RejectionReason {
  notALeaf,
  nonTargetLeaf,
  lowConfidence,
}

class ClassificationOutcome {
  const ClassificationOutcome._({
    required this.isRecognized,
    required this.predictedClassId,
    required this.confidence,
    this.plant,
    this.rejectionReason,
  });

  factory ClassificationOutcome.recognized({
    required String predictedClassId,
    required double confidence,
    required PlantInfo plant,
  }) {
    return ClassificationOutcome._(
      isRecognized: true,
      predictedClassId: predictedClassId,
      confidence: confidence,
      plant: plant,
    );
  }

  factory ClassificationOutcome.unrecognized({
    required String predictedClassId,
    required double confidence,
    required RejectionReason reason,
  }) {
    return ClassificationOutcome._(
      isRecognized: false,
      predictedClassId: predictedClassId,
      confidence: confidence,
      rejectionReason: reason,
    );
  }

  final bool isRecognized;
  final String predictedClassId;
  final double confidence;
  final PlantInfo? plant;
  final RejectionReason? rejectionReason;
}

/// External botanical or pharmacological reference link for a medicinal plant.
class ReferenceLink {
  const ReferenceLink({
    required this.title,
    required this.url,
  });

  factory ReferenceLink.fromJson(Map<String, dynamic> json) {
    return ReferenceLink(
      title: json['title'] as String? ?? 'Reference',
      url: json['url'] as String? ?? '',
    );
  }

  final String title;
  final String url;
}
