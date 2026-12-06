import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/plant_info.dart';
import '../theme/leafcheck_theme.dart';
import '../widgets/safety_badges.dart';
import 'plant_profile_screen.dart';

/// Compact result view displaying either an identified plant summary (with
/// status badges and a reference leaf preview) or a compact not-recognized card.
class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.imageBytes,
    required this.outcome,
  });

  final Uint8List imageBytes;
  final ClassificationOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final plant = outcome.plant;
    final recognized = outcome.isRecognized && plant != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(recognized ? 'Plant Identification' : 'Scan Result'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
          child: recognized
              ? _buildRecognizedContent(context, plant)
              : _buildUnrecognizedContent(context),
        ),
      ),
    );
  }

  Widget _buildRecognizedContent(BuildContext context, PlantInfo plant) {
    final textTheme = Theme.of(context).textTheme;
    final confidencePct = (outcome.confidence * 100).toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ScannedImageCard(
          imageBytes: imageBytes,
          badgeLabel: '$confidencePct% match',
          badgeColor: LeafCheckColors.forestGreen,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plant.commonName,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: LeafCheckColors.charcoalText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  plant.scientificName,
                  style: textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: LeafCheckColors.forestGreenMedium,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 10),
                SafetyBadges(plant: plant),
                const SizedBox(height: 12),
                _CompactReferenceLeafRow(
                  assetPath: plant.effectiveReferenceAsset,
                  commonName: plant.commonName,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PlantProfileScreen(
                  plant: plant,
                  scannedImageBytes: imageBytes,
                ),
              ),
            );
          },
          icon: const Icon(Icons.menu_book_rounded),
          label: const Text('View Plant Profile'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.camera_alt_rounded),
          label: const Text('Scan Another Leaf'),
        ),
        const SizedBox(height: 10),
        Text(
          'LeafCheck is AI and can make mistakes — always double-check.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            color: LeafCheckColors.mutedText,
          ),
        ),
      ],
    );
  }

  Widget _buildUnrecognizedContent(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final confidencePct = (outcome.confidence * 100).toStringAsFixed(0);

    final String detailMessage;
    switch (outcome.rejectionReason) {
      case RejectionReason.notALeaf:
        detailMessage =
            'No clear leaf detected. Frame a leaf clearly and try again.';
      case RejectionReason.nonTargetLeaf:
        detailMessage =
            'Outside the 15 supported medicinal herbs. Check the Library for supported species.';
      case RejectionReason.lowConfidence:
      case null:
        detailMessage =
            'Match confidence ($confidencePct%) is below the 70% threshold. Try brighter, even light.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ScannedImageCard(
          imageBytes: imageBytes,
          badgeLabel: 'Not Recognized',
          badgeColor: LeafCheckColors.cautionAmber,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 22,
                      color: LeafCheckColors.cautionAmber,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Leaf Not Recognized',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: LeafCheckColors.charcoalText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  detailMessage,
                  textAlign: TextAlign.justify,
                  style: textTheme.bodyMedium?.copyWith(
                    color: LeafCheckColors.mutedText,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: LeafCheckColors.softLeafSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Center a leaf in bright light or browse the Library manually.',
                    style: textTheme.bodySmall?.copyWith(
                      color: LeafCheckColors.forestGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Try Again'),
        ),
        const SizedBox(height: 10),
        Text(
          'LeafCheck is AI and can make mistakes — always double-check.',
          textAlign: TextAlign.center,
          style: textTheme.bodySmall?.copyWith(
            color: LeafCheckColors.mutedText,
          ),
        ),
      ],
    );
  }
}

class _CompactReferenceLeafRow extends StatelessWidget {
  const _CompactReferenceLeafRow({
    required this.assetPath,
    required this.commonName,
  });

  final String assetPath;
  final String commonName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: LeafCheckColors.softLeafSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LeafCheckColors.subtleBorder),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Image.asset(
                assetPath,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: Colors.white,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.eco_rounded,
                    color: LeafCheckColors.forestGreen,
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reference Leaf',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: LeafCheckColors.forestGreen,
                  ),
                ),
                Text(
                  'Expected leaf look for $commonName',
                  style: textTheme.bodySmall?.copyWith(
                    color: LeafCheckColors.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScannedImageCard extends StatelessWidget {
  const _ScannedImageCard({
    required this.imageBytes,
    required this.badgeLabel,
    required this.badgeColor,
  });

  final Uint8List imageBytes;
  final String badgeLabel;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          AspectRatio(
            aspectRatio: 1.55,
            child: Image.memory(
              imageBytes,
              fit: BoxFit.cover,
              width: double.infinity,
            ),
          ),
          Positioned(
            right: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badgeLabel,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}