import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/plant_info.dart';
import '../theme/leafcheck_theme.dart';
import '../widgets/safety_badges.dart';

/// Detailed offline profile view for an individual medicinal plant species.
class PlantProfileScreen extends StatefulWidget {
  const PlantProfileScreen({
    super.key,
    required this.plant,
    this.scannedImageBytes,
  });

  final PlantInfo plant;
  final Uint8List? scannedImageBytes;

  @override
  State<PlantProfileScreen> createState() => _PlantProfileScreenState();
}

class _PlantProfileScreenState extends State<PlantProfileScreen> {
  // Safety note stays expanded by default; benefits and profile start collapsed.
  bool _safetyExpanded = true;
  bool _benefitsExpanded = false;
  bool _labelsExpanded = false;
  bool _profileExpanded = false;

  List<String> get _resolvedBenefits {
    if (widget.plant.benefits.isNotEmpty) {
      return widget.plant.benefits;
    }
    if (widget.plant.isHerbal) {
      return [
        'Traditionally referenced in herbal and folk wellness practices. Verify exact preparation and dosage with a qualified practitioner.',
      ];
    }
    return [
      'No general medicinal benefit notes listed for this entry in the offline catalog.',
    ];
  }

  String get _herbalExplanation {
    if (widget.plant.herbalReason.trim().isNotEmpty) {
      return widget.plant.herbalReason.trim();
    }
    return widget.plant.isHerbal
        ? 'Marked Herbal because this species is included in the supported medicinal/herbal plant catalog.'
        : 'Not primarily classified as a traditional medicinal herb in this catalog.';
  }

  String get _edibleExplanation {
    if (widget.plant.edibleReason.trim().isNotEmpty) {
      return widget.plant.edibleReason.trim();
    }
    return widget.plant.isEdible
        ? 'Marked Edible because specific parts (such as leaves, shoots, or fruit) are consumed as food or tea when properly prepared.'
        : 'Not marked as a general food/edible item—do not eat raw or unprepared parts.';
  }

  String get _toxicityExplanation {
    if (widget.plant.toxicityReason.trim().isNotEmpty) {
      return widget.plant.toxicityReason.trim();
    }
    if (widget.plant.toxicityNote.trim().isNotEmpty) {
      return widget.plant.toxicityNote.trim();
    }
    return widget.plant.isToxic
        ? 'Marked Toxic / Caution due to potentially harmful compounds or adverse reactions.'
        : 'Marked Non-Toxic in standard reference notes, though improper use or allergies can still cause issues.';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final plant = widget.plant;
    final safetyBody = plant.toxicityNote.trim().isNotEmpty
        ? plant.toxicityNote.trim()
        : _toxicityExplanation;

    return Scaffold(
      appBar: AppBar(
        title: Text(plant.commonName),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plant.commonName,
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: LeafCheckColors.charcoalText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        plant.scientificName,
                        style: textTheme.titleMedium?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: LeafCheckColors.forestGreenMedium,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SafetyBadges(plant: plant),
                      const SizedBox(height: 16),
                      _ReferenceLeafBox(
                        assetPath: plant.effectiveReferenceAsset,
                        commonName: plant.commonName,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _CollapsibleSectionCard(
                title: plant.isToxic ? 'Toxicity & Safety Note' : 'Safety Note',
                icon: plant.isToxic
                    ? Icons.warning_amber_rounded
                    : Icons.health_and_safety_outlined,
                accentColor: plant.isToxic
                    ? LeafCheckColors.toxicRed
                    : LeafCheckColors.forestGreen,
                expanded: _safetyExpanded,
                onToggle: () =>
                    setState(() => _safetyExpanded = !_safetyExpanded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      safetyBody,
                      textAlign: TextAlign.justify,
                      style: textTheme.bodyMedium?.copyWith(
                        color: LeafCheckColors.charcoalText,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'LeafCheck provides offline educational reference only. Always verify plant identity and safe preparation before use.',
                      textAlign: TextAlign.justify,
                      style: textTheme.bodySmall?.copyWith(
                        color: LeafCheckColors.mutedText,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _CollapsibleSectionCard(
                title: 'Well-Known Benefits',
                icon: Icons.eco_outlined,
                accentColor: LeafCheckColors.forestGreen,
                expanded: _benefitsExpanded,
                onToggle: () =>
                    setState(() => _benefitsExpanded = !_benefitsExpanded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _resolvedBenefits
                      .map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '•  ',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: LeafCheckColors.forestGreen,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  item,
                                  textAlign: TextAlign.justify,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: LeafCheckColors.charcoalText,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 12),
              _CollapsibleSectionCard(
                title: 'Why Herbal, Edible, or Toxic?',
                icon: Icons.label_outline_rounded,
                accentColor: LeafCheckColors.forestGreen,
                expanded: _labelsExpanded,
                onToggle: () =>
                    setState(() => _labelsExpanded = !_labelsExpanded),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ReasonRow(
                      label: 'Herbal',
                      text: _herbalExplanation,
                    ),
                    const SizedBox(height: 10),
                    _ReasonRow(
                      label: 'Edible',
                      text: _edibleExplanation,
                    ),
                    const SizedBox(height: 10),
                    _ReasonRow(
                      label: plant.isToxic ? 'Toxic / Caution' : 'Toxicity',
                      text: _toxicityExplanation,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _CollapsibleSectionCard(
                title: 'Leaf & Plant Profile',
                icon: Icons.menu_book_rounded,
                accentColor: LeafCheckColors.forestGreen,
                expanded: _profileExpanded,
                onToggle: () =>
                    setState(() => _profileExpanded = !_profileExpanded),
                child: Text(
                  plant.description,
                  textAlign: TextAlign.justify,
                  style: textTheme.bodyMedium?.copyWith(
                    color: LeafCheckColors.charcoalText,
                    height: 1.55,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'LeafCheck is AI and can make mistakes — always double-check.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: LeafCheckColors.mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReferenceLeafBox extends StatelessWidget {
  const _ReferenceLeafBox({
    required this.assetPath,
    required this.commonName,
  });

  final String assetPath;
  final String commonName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: LeafCheckColors.softLeafSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LeafCheckColors.subtleBorder),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 72,
              height: 72,
              child: Image.asset(
                assetPath,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: Colors.white,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.eco_rounded,
                    color: LeafCheckColors.forestGreen,
                    size: 28,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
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
                const SizedBox(height: 2),
                Text(
                  'Sample leaf appearance for $commonName.',
                  style: textTheme.bodySmall?.copyWith(
                    color: LeafCheckColors.mutedText,
                    height: 1.35,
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

class _CollapsibleSectionCard extends StatelessWidget {
  const _CollapsibleSectionCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.expanded,
    required this.onToggle,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Color accentColor;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: accentColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: LeafCheckColors.charcoalText,
                      ),
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: LeafCheckColors.mutedText,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
              child: child,
            ),
          ],
        ],
      ),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({
    required this.label,
    required this.text,
  });

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: LeafCheckColors.forestGreen,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          text,
          textAlign: TextAlign.justify,
          style: textTheme.bodyMedium?.copyWith(
            color: LeafCheckColors.charcoalText,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}