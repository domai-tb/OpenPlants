import 'dart:io' show File;

import 'package:material_ui/material_ui.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/constants.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/plant_collection/plant_collection_item_entity.dart';
import 'package:openplants/pages/plant_collection/plant_collection_usecases.dart';
import 'package:openplants/pages/room_profiles/room_profiles_usecases.dart';

const _grayscaleMatrix = <double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
];

/// Section widget that displays the plant collection as a searchable,
/// filterable grid within the today dashboard.
///
/// Filter state (search query, care-status filter, room filter) is
/// managed externally by the parent and passed via constructor — the
/// state reacts to changes through `didUpdateWidget`.
class PlantGridSection extends StatefulWidget {
  /// Called when a plant card is tapped with the plant's ID.
  final ValueChanged<String> onNavigateToPlantDetail;

  /// Current search query (empty string = no search).
  final String query;

  /// Active care-status filter, or `null` for "All".
  final CareStatus? filterStatus;

  /// Active room-id filter, or `null` for "All".
  final String? filterRoomId;

  /// Called after room names are loaded so the parent can render room
  /// filter chips in the fixed section of the page layout.
  final ValueChanged<Map<String, String>>? onRoomNamesChanged;

  /// Whether dead plants are included. Defaults to false.
  final bool deadOnly;

  const PlantGridSection({
    super.key,
    required this.onNavigateToPlantDetail,
    this.query = '',
    this.filterStatus,
    this.filterRoomId,
    this.onRoomNamesChanged,
    this.deadOnly = false,
  });

  @override
  State<PlantGridSection> createState() => PlantGridSectionState();
}

class PlantGridSectionState extends State<PlantGridSection> {
  late PlantCollectionUsecases _usecases;
  late RoomProfilesUsecases _roomUsecases;
  bool _wired = false;

  List<PlantEntity> _plants = [];
  Map<String, String> _roomNames = {};
  bool _loading = true;

  /// Reloads plants and room data. Called externally after navigation.
  Future<void> reload() => _load();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wired) return;
    _usecases = AppScope.of(context).services.plantCollection;
    _roomUsecases = AppScope.of(context).services.roomProfiles;
    _wired = true;
    _load();
  }

  @override
  void didUpdateWidget(PlantGridSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query ||
        oldWidget.filterStatus != widget.filterStatus ||
        oldWidget.filterRoomId != widget.filterRoomId ||
        oldWidget.deadOnly != widget.deadOnly) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    try {
      final roomNames = <String, String>{};
      try {
        final rooms = await _roomUsecases.getAll();
        for (final room in rooms) {
          roomNames[room.id] = room.name;
        }
      } catch (_) {
        // Keep the plant collection visible even if room metadata is corrupt.
      }

      var plants = await _usecases.loadPlants();
      plants = widget.deadOnly
          ? plants.where((plant) => plant.isDead).toList()
          : plants.where((plant) => !plant.isDead).toList();
      final query = widget.query.trim().toLowerCase();
      if (query.isNotEmpty) {
        plants = plants.where((plant) => plant.name.toLowerCase().contains(query)).toList();
      }
      if (widget.filterStatus != null) {
        plants = plants.where((plant) => plant.effectiveCareStatus == widget.filterStatus).toList();
      }

      // Apply room filter.
      if (widget.filterRoomId != null) {
        if (widget.filterRoomId == kUnassignedSentinel) {
          plants = plants.where((p) => p.roomId == null).toList();
        } else {
          plants = plants.where((p) => p.roomId == widget.filterRoomId).toList();
        }
      }

      if (!mounted) return;
      setState(() {
        _plants = plants;
        _roomNames = roomNames;
        _loading = false;
      });
      widget.onRoomNamesChanged?.call(roomNames);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;

    // Grid or empty / loading state — filter controls are rendered
    // by the parent in the fixed section of the page layout.
    if (_loading) {
      return _buildLoadingGrid(theme, l10n);
    } else if (_plants.isEmpty) {
      return _buildEmptyState(theme, l10n);
    } else {
      return _buildPlantGrid(theme, l10n);
    }
  }

  Widget _buildPlantGrid(ThemeData theme, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.8,
        ),
        itemCount: _plants.length,
        itemBuilder: (context, index) => _buildPlantCard(context, _plants[index]),
      ),
    );
  }

  Widget _buildPlantCard(BuildContext context, PlantEntity plant) {
    final theme = Theme.of(context);

    return Material(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onNavigateToPlantDetail(plant.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Photo area.
            Expanded(
              child: plant.isDead
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        ColorFiltered(
                          colorFilter: const ColorFilter.matrix(_grayscaleMatrix),
                          child: plant.photoPath != null
                              ? Image.file(
                                  File(plant.photoPath!),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => _plantPlaceholder(theme),
                                )
                              : _plantPlaceholder(theme),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                            child: const Text('💀', style: TextStyle(fontSize: 16)),
                          ),
                        ),
                      ],
                    )
                  : Container(
                      width: double.infinity,
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: plant.photoPath != null
                          ? Image.file(
                              File(plant.photoPath!),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => _plantPlaceholder(theme),
                            )
                          : _plantPlaceholder(theme),
                    ),
            ),
            // Info area.
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plant.name,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (plant.speciesName != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      plant.speciesName!,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: plant.isDead ? theme.colorScheme.onSurfaceVariant : _careStatusColor(plant.effectiveCareStatus),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (plant.isDead)
                        Flexible(
                          child: Text(
                            context.l10n.plantDead,
                            style: theme.textTheme.labelSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        )
                      else if (plant.roomId != null && _roomNames.containsKey(plant.roomId))
                        Flexible(
                          child: Text(
                            _roomNames[plant.roomId]!,
                            style: theme.textTheme.labelSmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _careStatusColor(CareStatus status) {
    return switch (status) {
      CareStatus.happy => Colors.green,
      CareStatus.needsWater => Colors.blue,
      CareStatus.needsFertilizer => Colors.orange,
      CareStatus.needsAttention => Colors.red,
    };
  }

  Widget _plantPlaceholder(ThemeData theme) {
    return Center(
      child: Icon(
        Icons.yard_outlined,
        size: 40,
        color: theme.colorScheme.primary.withValues(alpha: 0.5),
      ),
    );
  }

  Widget _buildLoadingGrid(ThemeData theme, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.8,
        ),
        itemCount: 4,
        itemBuilder: (context, index) => Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Column(
          children: [
            Icon(
              Icons.search_off,
              size: 48,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.plantCollectionEmpty,
              style: theme.textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
