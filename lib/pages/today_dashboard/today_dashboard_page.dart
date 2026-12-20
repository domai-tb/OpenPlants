import 'package:material_ui/material_ui.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/core/constants.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/diagnosis/diagnosis_page.dart';
import 'package:openplants/pages/home/home_page.dart';
import 'package:openplants/pages/home/widgets/page_navigation_animation.dart';
import 'package:openplants/pages/plant_collection/plant_collection_detail_page.dart';
import 'package:openplants/pages/plant_collection/plant_collection_form_page.dart';
import 'package:openplants/pages/plant_collection/plant_collection_item_entity.dart';
import 'package:openplants/pages/plant_identification/plant_identification_page.dart';
import 'package:openplants/pages/today_dashboard/plant_grid_section.dart';
import 'package:openplants/pages/today_dashboard/today_dashboard_entity.dart';
import 'package:openplants/pages/today_dashboard/today_dashboard_usecases.dart';
import 'package:openplants/widgets/app_search_bar.dart';

class TodayDashboardPage extends StatefulWidget {
  final GlobalKey<NavigatorState> mainNavigatorKey;
  final GlobalKey<AnimatedEntryState> pageEntryAnimationKey;
  final GlobalKey<AnimatedExitState> pageExitAnimationKey;

  /// Notifies this page to reload data after a tab switch.
  final Listenable? tabSwitchNotifier;

  const TodayDashboardPage({
    super.key,
    required this.mainNavigatorKey,
    required this.pageEntryAnimationKey,
    required this.pageExitAnimationKey,
    this.tabSwitchNotifier,
  });

  @override
  State<TodayDashboardPage> createState() => _TodayDashboardPageState();
}

class _TodayDashboardPageState extends State<TodayDashboardPage>
    with AutomaticKeepAliveClientMixin<TodayDashboardPage> {
  final GlobalKey<RefreshIndicatorState> _refreshIndicatorKey = GlobalKey<RefreshIndicatorState>();
  final GlobalKey<PlantGridSectionState> _plantGridKey = GlobalKey<PlantGridSectionState>();
  final ScrollController _scrollController = ScrollController();

  late TodayDashboardUsecases _usecases;
  bool _wired = false;

  DashboardData? _data;
  bool _loading = true;
  String? _error;

  // ── Filter-state for the plant grid (lifted from PlantGridSection) ──
  bool _showSearch = false;
  String _query = '';
  CareStatus? _filterStatus;
  String? _filterRoomId;
  bool _showDeadOnly = false;
  Map<String, String> _roomNames = {};

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wired) return;
    _usecases = AppScope.of(context).services.todayDashboard;
    _wired = true;
    widget.tabSwitchNotifier?.addListener(_reloadOnTabSwitch);
    _load();
  }

  void _reloadOnTabSwitch() {
    _load();
  }

  @override
  void dispose() {
    widget.tabSwitchNotifier?.removeListener(_reloadOnTabSwitch);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _usecases.getDashboardData();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final theme = Theme.of(context);
    final l10n = context.l10n;

    return AnimatedExit(
      key: widget.pageExitAnimationKey,
      child: AnimatedEntry(
        key: widget.pageEntryAnimationKey,
        child: Scaffold(
          backgroundColor: theme.colorScheme.surface,
          body: SafeArea(
            bottom: false,
            child: _buildBody(theme, l10n),
          ),
        ),
      ),
    );
  }

  Future<void> _openAddPlant() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PlantCollectionFormPage()),
    );
    if (mounted) {
      await _load();
      await _plantGridKey.currentState?.reload();
    }
  }

  Future<void> _openPlantDetail(String plantId) async {
    final usecases = AppScope.of(context).services.plantCollection;
    try {
      final plants = await usecases.loadPlants();
      if (!mounted) return;
      final plant = plants.firstWhere(
        (p) => p.id == plantId,
        orElse: () => throw PlantNotFoundException(plantId),
      );
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => PlantCollectionDetailPage(plant: plant)),
      );
      if (mounted) {
        await _load();
        await _plantGridKey.currentState?.reload();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Plant not found')),
      );
    }
  }

  Widget _buildBody(ThemeData theme, AppLocalizations l10n) {
    if (_loading) {
      return _buildLoadingState(theme);
    }

    if (_error != null) {
      return _buildErrorState(theme, l10n);
    }

    final data = _data;
    if (data == null || (data.isEmpty && !_showDeadOnly)) {
      return _OnboardingEmptyState(
        onNavigateToAddPlant: _openAddPlant,
        onShowDeadOnly: data != null && data.deadPlantCount > 0 ? () => setState(() => _showDeadOnly = true) : null,
      );
    }

    return Column(
      children: [
        // ── Fixed section (header, actions, filters) ────────────────
        _buildHeader(theme, l10n),
        const SizedBox(height: 8),
        _QuickActionStrip(
          onNavigateToAddPlant: _openAddPlant,
        ),
        const SizedBox(height: 24),
        _buildFilterControls(theme, l10n),
        const SizedBox(height: 12),
        // ── Scrollable section (plant grid) ───────────────────────────
        Expanded(
          child: RefreshIndicator(
            key: _refreshIndicatorKey,
            onRefresh: _load,
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.zero,
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      PlantGridSection(
                        key: _plantGridKey,
                        onNavigateToPlantDetail: _openPlantDetail,
                        query: _query,
                        filterStatus: _filterStatus,
                        filterRoomId: _filterRoomId,
                        deadOnly: _showDeadOnly,
                        onRoomNamesChanged: _onRoomNamesChanged,
                      ),
                      const SizedBox(height: 32),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(ThemeData theme, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Text(
        l10n.myPlantsTitle,
        style: theme.textTheme.displayMedium,
        textAlign: TextAlign.center,
      ),
    );
  }

  /// Filters and search controls for the plant grid — rendered in the
  /// fixed (non-scrolling) section of the page layout.
  Widget _buildFilterControls(ThemeData theme, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header with search toggle.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.plantCollectionTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                icon: Icon(_showSearch ? Icons.close : Icons.search),
                onPressed: _onToggleSearch,
              ),
            ],
          ),
        ),
        // Search bar (toggled).
        if (_showSearch) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AppSearchBar(
              arrowHidden: true,
              onBack: () {},
              onChange: _onSearchChanged,
            ),
          ),
        ],
        const SizedBox(height: 8),
        // Care status filter chips.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _FilterChipWidget(
                label: l10n.filterAll,
                selected: _filterStatus == null && !_showDeadOnly,
                onTap: () {
                  _onFilterStatusChanged(null);
                  setState(() => _showDeadOnly = false);
                },
              ),
              _FilterChipWidget(
                label: l10n.careStatusNeedsWater,
                selected: _filterStatus == CareStatus.needsWater,
                onTap: () => _onFilterStatusChanged(CareStatus.needsWater),
              ),
              _FilterChipWidget(
                label: l10n.careStatusNeedsFertilizer,
                selected: _filterStatus == CareStatus.needsFertilizer,
                onTap: () => _onFilterStatusChanged(CareStatus.needsFertilizer),
              ),
              _FilterChipWidget(
                label: l10n.plantDead,
                selected: _showDeadOnly,
                onTap: () => setState(() => _showDeadOnly = !_showDeadOnly),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Room filter chips (horizontal scroll).
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChipWidget(
                  label: 'All Rooms',
                  selected: _filterRoomId == null,
                  onTap: () => _onFilterRoomChanged(null),
                ),
                const SizedBox(width: 8),
                ..._roomNames.entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterChipWidget(
                      label: entry.value,
                      selected: _filterRoomId == entry.key,
                      onTap: () => _onFilterRoomChanged(entry.key),
                    ),
                  ),
                ),
                if (_roomNames.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterChipWidget(
                      label: 'Unassigned',
                      selected: _filterRoomId == kUnassignedSentinel,
                      onTap: () => _onFilterRoomChanged(kUnassignedSentinel),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Filter state callbacks ──────────────────────────────────────────

  void _onToggleSearch() {
    setState(() {
      _showSearch = !_showSearch;
      if (!_showSearch && _query.isNotEmpty) {
        _query = '';
      }
    });
  }

  void _onSearchChanged(String q) {
    setState(() => _query = q);
  }

  void _onFilterStatusChanged(CareStatus? status) {
    setState(() {
      _filterStatus = _filterStatus == status ? null : status;
    });
  }

  void _onFilterRoomChanged(String? roomId) {
    setState(() {
      _filterRoomId = _filterRoomId == roomId ? null : roomId;
    });
  }

  void _onRoomNamesChanged(Map<String, String> roomNames) {
    if (mounted) {
      setState(() => _roomNames = roomNames);
    }
  }

  Widget _buildErrorState(ThemeData theme, AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.errorMessage,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            FilledButton.tonalIcon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: Text(l10n.plantIdTryAgain),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(
        left: 20,
        right: 20,
        top: 60,
      ),
      child: ListView(
        children: [
          _buildHeader(theme, context.l10n),
          const SizedBox(height: 24),
          _buildShimmerBlock(theme, height: 48),
          const SizedBox(height: 24),
          _buildShimmerBlock(theme),
          const SizedBox(height: 12),
          _buildShimmerBlock(theme),
          const SizedBox(height: 12),
          _buildShimmerBlock(theme, width: 200),
        ],
      ),
    );
  }

  Widget _buildShimmerBlock(
    ThemeData theme, {
    double height = 72,
    double? width,
  }) {
    return _ShimmerPlaceholder(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

// ─── Shimmer Placeholder ────────────────────────────────────────────────────

class _ShimmerPlaceholder extends StatefulWidget {
  final Widget child;

  const _ShimmerPlaceholder({required this.child});

  @override
  State<_ShimmerPlaceholder> createState() => _ShimmerPlaceholderState();
}

class _ShimmerPlaceholderState extends State<_ShimmerPlaceholder> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: 0.3 + (_controller.value * 0.4),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

// ─── Quick Action Strip ─────────────────────────────────────────────────────

class _QuickActionStrip extends StatelessWidget {
  final VoidCallback? onNavigateToAddPlant;

  const _QuickActionStrip({
    this.onNavigateToAddPlant,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _ActionButton(
              icon: Icons.add_circle_outline,
              label: l10n.quickAddPlant,
              color: theme.colorScheme.primary,
              onTap: () {
                onNavigateToAddPlant?.call();
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionButton(
              icon: Icons.camera_alt_outlined,
              label: l10n.quickIdentify,
              color: theme.colorScheme.secondary,
              onTap: () {
                PlantIdentificationPage.showAsModal(context);
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionButton(
              icon: Icons.healing_outlined,
              label: l10n.quickDiagnose,
              color: theme.colorScheme.tertiary,
              onTap: () {
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(builder: (_) => const DiagnosisPage()),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 6),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Onboarding Empty State ─────────────────────────────────────────────────

class _OnboardingEmptyState extends StatelessWidget {
  final VoidCallback? onNavigateToAddPlant;
  final VoidCallback? onShowDeadOnly;

  const _OnboardingEmptyState({this.onNavigateToAddPlant, this.onShowDeadOnly});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.yard_outlined,
              size: 80,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 24),
            Text(
              l10n.noPlantsYet,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              l10n.addYourFirstPlant,
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () {
                onNavigateToAddPlant?.call();
              },
              icon: const Icon(Icons.add),
              label: Text(l10n.quickAddPlant),
            ),
            if (onShowDeadOnly != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: onShowDeadOnly,
                icon: const Text('💀', style: TextStyle(fontSize: 18)),
                label: Text(l10n.plantDead),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Filter Chip Widget ──────────────────────────────────────────────────

class _FilterChipWidget extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipWidget({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.primary : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: selected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}
