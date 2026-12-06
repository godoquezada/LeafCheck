import 'package:material_ui/material_ui.dart';

import '../models/plant_info.dart';
import '../theme/leafcheck_theme.dart';

/// Displays distinct Herbal, Edible, and Toxic status badges.
class SafetyBadges extends StatelessWidget {
  const SafetyBadges({
    super.key,
    required this.plant,
  });

  final PlantInfo plant;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _StatusChip(
              icon: Icons.spa_rounded,
              label: plant.isHerbal ? 'Herbal' : 'Non-Herbal',
              foreground: plant.isHerbal
                  ? LeafCheckColors.forestGreen
                  : LeafCheckColors.mutedText,
              background: plant.isHerbal
                  ? LeafCheckColors.softLeafSurface
                  : LeafCheckColors.warmOffWhite,
              borderColor: plant.isHerbal
                  ? LeafCheckColors.sageGreen.withValues(alpha: 0.45)
                  : LeafCheckColors.subtleBorder,
            ),
            _StatusChip(
              icon: plant.isEdible
                  ? Icons.restaurant_rounded
                  : Icons.no_food_rounded,
              label: plant.isEdible ? 'Edible' : 'Not Edible',
              foreground: plant.isEdible
                  ? LeafCheckColors.edibleGreen
                  : LeafCheckColors.mutedText,
              background: plant.isEdible
                  ? LeafCheckColors.edibleBg
                  : LeafCheckColors.warmOffWhite,
              borderColor: plant.isEdible
                  ? LeafCheckColors.edibleGreen.withValues(alpha: 0.4)
                  : LeafCheckColors.subtleBorder,
            ),
            _StatusChip(
              icon: plant.isToxic
                  ? Icons.warning_amber_rounded
                  : Icons.verified_user_rounded,
              label: plant.isToxic ? 'Toxic / Caution' : 'Non-Toxic',
              foreground: plant.isToxic
                  ? LeafCheckColors.toxicRed
                  : LeafCheckColors.forestGreenMedium,
              background: plant.isToxic
                  ? LeafCheckColors.toxicBg
                  : LeafCheckColors.softLeafSurface,
              borderColor: plant.isToxic
                  ? LeafCheckColors.toxicRed.withValues(alpha: 0.45)
                  : LeafCheckColors.sageGreen.withValues(alpha: 0.4),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.icon,
    required this.label,
    required this.foreground,
    required this.background,
    required this.borderColor,
  });

  final IconData icon;
  final String label;
  final Color foreground;
  final Color background;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: foreground),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
