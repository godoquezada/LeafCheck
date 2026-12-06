import 'package:material_ui/material_ui.dart';

import '../models/plant_info.dart';
import '../screens/plant_profile_screen.dart';
import '../services/leaf_classifier_service.dart';
import '../theme/leafcheck_theme.dart';

enum _LibraryFilter { all, herbal, edible, toxic }

/// Searchable offline medicinal plant dictionary view.
///
/// Filters out rejection classes (`32_non_target_leaf`, `34_not_a_leaf`),
/// provides an `(i)` legend explaining the row status icons, and opens
/// [PlantProfileScreen] when any species card is tapped.
class PlantLibraryView extends StatefulWidget {
  const PlantLibraryView({
    super.key,
    required this.plants,
    this.isLoading = false,
  });

  final List<PlantInfo> plants;
  final bool isLoading;

  @override
  State<PlantLibraryView> createState() => _PlantLibraryViewState();
}

class _PlantLibraryViewState extends State<PlantLibraryView> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  _LibraryFilter _selectedFilter = _LibraryFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<PlantInfo> get _supportedSpecies {
    return widget.plants
        .where(
          (p) =>
              p.id != LeafClassifierService.nonTargetLeafClassId &&
              p.id != LeafClassifierService.notALeafClassId,
        )
        .toList(growable: false);
  }

  List<PlantInfo> get _filteredPlants {
    final normalizedQuery = _query.trim().toLowerCase();

    return _supportedSpecies.where((plant) {
      final matchesFilter = switch (_selectedFilter) {
        _LibraryFilter.all => true,
        _LibraryFilter.herbal => plant.isHerbal,
        _LibraryFilter.edible => plant.isEdible,
        _LibraryFilter.toxic => plant.isToxic,
      };
      if (!matchesFilter) return false;

      if (normalizedQuery.isEmpty) return true;
      return plant.commonName.toLowerCase().contains(normalizedQuery) ||
          plant.scientificName.toLowerCase().contains(normalizedQuery);
    }).toList(growable: false);
  }

  void _showIconLegendDialog() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: LeafCheckColors.warmOffWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: LeafCheckColors.forestGreen,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Plant Status Icons',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: LeafCheckColors.charcoalText,
                  ),
                ),
              ),
            ],
          ),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _LegendItemRow(
                icon: Icons.spa_outlined,
                iconColor: LeafCheckColors.sageGreen,
                title: 'Non-Toxic Medicinal Species',
                description:
                    'Supported medicinal herb with no acute toxicity flag in the offline catalog.',
              ),
              SizedBox(height: 14),
              _LegendItemRow(
                icon: Icons.warning_amber_rounded,
                iconColor: LeafCheckColors.toxicRed,
                title: 'Toxic / Caution Warning',
                description:
                    'Contains toxic compounds or requires strict handling/preparation caution. Tap the plant to read its safety warning.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Got it'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final supportedCount = _supportedSpecies.length;
    final visiblePlants = _filteredPlants;

    return ColoredBox(
      color: LeafCheckColors.warmOffWhite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 12, 4),
            child: Row(
              children: [
                const Icon(
                  Icons.eco_rounded,
                  color: LeafCheckColors.forestGreen,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Supported Medicinal Plants',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: LeafCheckColors.charcoalText,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'What do these icons mean?',
                  onPressed: _showIconLegendDialog,
                  icon: const Icon(
                    Icons.info_outline_rounded,
                    color: LeafCheckColors.forestGreen,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search common or scientific name...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: LeafCheckColors.subtleBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: LeafCheckColors.subtleBorder,
                  ),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(
              children: [
                _buildFilterChip('All', _LibraryFilter.all),
                const SizedBox(width: 8),
                _buildFilterChip('Herbal', _LibraryFilter.herbal),
                const SizedBox(width: 8),
                _buildFilterChip('Edible', _LibraryFilter.edible),
                const SizedBox(width: 8),
                _buildFilterChip('Toxic / Caution', _LibraryFilter.toxic),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: widget.isLoading && supportedCount == 0
                ? const Center(
                    child: CircularProgressIndicator(
                      color: LeafCheckColors.forestGreen,
                    ),
                  )
                : visiblePlants.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No medicinal plants match your search or filter.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium?.copyWith(
                              color: LeafCheckColors.mutedText,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        itemCount: visiblePlants.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final plant = visiblePlants[index];
                          return Card(
                            child: ListTile(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => PlantProfileScreen(
                                      plant: plant,
                                    ),
                                  ),
                                );
                              },
                              title: Text(
                                plant.commonName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: LeafCheckColors.charcoalText,
                                ),
                              ),
                              subtitle: Text(
                                plant.scientificName,
                                style: const TextStyle(
                                  fontStyle: FontStyle.italic,
                                  color: LeafCheckColors.forestGreenMedium,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    plant.isToxic
                                        ? Icons.warning_amber_rounded
                                        : Icons.spa_outlined,
                                    color: plant.isToxic
                                        ? LeafCheckColors.toxicRed
                                        : LeafCheckColors.sageGreen,
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: LeafCheckColors.mutedText,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, _LibraryFilter filter) {
    final selected = _selectedFilter == filter;
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _selectedFilter = filter),
      selectedColor: LeafCheckColors.softLeafSurface,
      checkmarkColor: LeafCheckColors.forestGreen,
      labelStyle: TextStyle(
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected
            ? LeafCheckColors.forestGreen
            : LeafCheckColors.charcoalText,
      ),
    );
  }
}

class _LegendItemRow extends StatelessWidget {
  const _LegendItemRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: LeafCheckColors.charcoalText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 13,
                  color: LeafCheckColors.mutedText,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}