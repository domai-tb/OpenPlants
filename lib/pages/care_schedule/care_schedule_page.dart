import 'package:material_ui/material_ui.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/care_schedule/care_schedule_usecases.dart';
import 'package:openplants/pages/care_schedule/care_task.dart';
import 'package:openplants/pages/care_schedule/care_task_type.dart';
import 'package:openplants/pages/notifications/notification_entity.dart';
import 'package:openplants/pages/care_schedule/widgets/care_task_card.dart';
import 'package:openplants/pages/care_schedule/widgets/empty_schedule_state.dart';
import 'package:openplants/pages/home/widgets/page_navigation_animation.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_extensions.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_item_entity.dart';

/// Care schedule page — dashboard showing overdue, due-today, and upcoming tasks.
class CareSchedulePage extends StatefulWidget {
  final GlobalKey<AnimatedEntryState> pageEntryAnimationKey;
  final GlobalKey<AnimatedExitState> pageExitAnimationKey;

  /// Notifies this page to reload data after a tab switch.
  final Listenable? tabSwitchNotifier;
  final ValueNotifier<NotificationPayload?>? notificationPayloadNotifier;

  const CareSchedulePage({
    super.key,
    required this.pageEntryAnimationKey,
    required this.pageExitAnimationKey,
    this.tabSwitchNotifier,
    this.notificationPayloadNotifier,
  });

  @override
  State<CareSchedulePage> createState() => _CareSchedulePageState();
}

class _CareSchedulePageState extends State<CareSchedulePage> with AutomaticKeepAliveClientMixin<CareSchedulePage> {
  final GlobalKey<RefreshIndicatorState> _refreshIndicatorKey = GlobalKey<RefreshIndicatorState>();
  final ScrollController _scrollController = ScrollController();

  late CareScheduleUsecases _usecases;
  bool _wired = false;

  List<CareTask> _tasks = [];
  List<String> _plantNames = [];
  List<SymptomLogEntry> _recentSymptoms = [];
  Map<String, ({String name, String environment})> _taskRoomContext = {};
  bool _loading = true;
  bool _loadFailed = false;
  String? _selectedPlantId;
  CareTaskType? _selectedTaskType;
  bool _completedEarlyExpanded = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wired) return;
    _usecases = AppScope.of(context).services.careSchedule;
    _wired = true;
    widget.tabSwitchNotifier?.addListener(_reloadOnTabSwitch);
    widget.notificationPayloadNotifier?.addListener(_applyNotificationTarget);
    _load();
  }

  void _reloadOnTabSwitch() {
    _load();
  }

  void _applyNotificationTarget() {
    final payload = widget.notificationPayloadNotifier?.value;
    if (payload == null || _loading || _loadFailed) return;

    CareTask? matchingTask;
    for (final task in _tasks) {
      final taskType = task.taskType.builtIn?.name ?? task.taskType.customName;
      if (task.plantId == payload.plantId && taskType == payload.taskType) {
        matchingTask = task;
        break;
      }
    }
    final plantExists = _tasks.any((task) => task.plantId == payload.plantId);

    setState(() {
      _selectedPlantId = plantExists ? payload.plantId : null;
      _selectedTaskType = matchingTask?.taskType;
    });
    widget.notificationPayloadNotifier?.value = null;
  }

  @override
  void dispose() {
    widget.tabSwitchNotifier?.removeListener(_reloadOnTabSwitch);
    widget.notificationPayloadNotifier?.removeListener(_applyNotificationTarget);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final result = await _usecases.getSchedule();
      if (!mounted) return;

      // Load recent symptom entries for the timeline
      final symptomLogger = AppScope.of(context).services.symptomLogger;
      final allSymptoms = await symptomLogger.getAllSymptoms();
      allSymptoms.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      final plantNames = result.tasks.map((t) => t.plantName).toSet().toList()..sort();
      if (!mounted) return;
      setState(() {
        _tasks = result.tasks;
        _plantNames = plantNames;
        _recentSymptoms = allSymptoms.take(20).toList();
        _taskRoomContext = result.roomContext;
        _loading = false;
        _loadFailed = false;
      });
      _applyNotificationTarget();
    } catch (e) {
      if (!mounted) return;
      debugPrint('Failed to load care schedule: $e');
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  List<CareTask> get _filteredTasks {
    var tasks = _tasks;

    if (_selectedPlantId != null) {
      tasks = tasks.where((t) => t.plantId == _selectedPlantId).toList();
    }

    if (_selectedTaskType != null) {
      tasks = tasks.where((t) => t.taskType == _selectedTaskType).toList();
    }

    return tasks;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    return AnimatedExit(
      key: widget.pageExitAnimationKey,
      child: AnimatedEntry(
        key: widget.pageEntryAnimationKey,
        child: Scaffold(
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : _loadFailed
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(context.l10n.generalFailureMessage),
                          TextButton(
                            onPressed: _load,
                            child: Text(context.l10n.plantIdTryAgain),
                          ),
                        ],
                      ),
                    )
                  : _tasks.isEmpty && _recentSymptoms.isEmpty
                      ? const EmptyScheduleState()
                      : RefreshIndicator(
                          key: _refreshIndicatorKey,
                          onRefresh: _load,
                          child: _buildContent(theme),
                        ),
        ),
      ),
    );
  }

  Widget _buildContent(ThemeData theme) {
    final filtered = _filteredTasks;
    final overdue = filtered.where((t) => t.status == CareTaskStatus.overdue).toList();
    final dueToday = filtered.where((t) => t.status == CareTaskStatus.dueToday).toList();
    final upcoming = filtered.where((t) => t.status == CareTaskStatus.upcoming).toList();
    final completedEarly = filtered.where((t) => t.status == CareTaskStatus.justCompleted).toList();
    final hasContent = overdue.isNotEmpty || dueToday.isNotEmpty || upcoming.isNotEmpty || completedEarly.isNotEmpty;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text(
            context.l10n.careScheduleTitle,
            style: theme.textTheme.displayMedium,
            textAlign: TextAlign.center,
          ),
        ),
        _buildFilters(theme),
        Expanded(
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              if (overdue.isNotEmpty) ...[
                _buildSectionHeader(theme, context.l10n.careScheduleOverdue, Colors.red),
                ...overdue.map(
                  (task) {
                    final roomCtx = _taskRoomContext[task.plantId];
                    return CareTaskCard(
                      task: task,
                      roomName: roomCtx?.name,
                      roomEnvironmentSummary: roomCtx?.environment,
                      onDone: () => _completeTask(task),
                      onSnooze: (days) => _snoozeTask(task, days),
                      onSkip: () => _skipTask(task),
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],
              if (dueToday.isNotEmpty) ...[
                _buildSectionHeader(theme, context.l10n.careScheduleDueToday, Colors.orange),
                ...dueToday.map(
                  (task) {
                    final roomCtx = _taskRoomContext[task.plantId];
                    return CareTaskCard(
                      task: task,
                      roomName: roomCtx?.name,
                      roomEnvironmentSummary: roomCtx?.environment,
                      onDone: () => _completeTask(task),
                      onSnooze: (days) => _snoozeTask(task, days),
                      onSkip: () => _skipTask(task),
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],
              if (upcoming.isNotEmpty) ...[
                _buildSectionHeader(theme, context.l10n.careScheduleUpcoming, Colors.green),
                ...upcoming.map(
                  (task) {
                    final roomCtx = _taskRoomContext[task.plantId];
                    return CareTaskCard(
                      task: task,
                      roomName: roomCtx?.name,
                      roomEnvironmentSummary: roomCtx?.environment,
                      onDone: () => _completeTask(task),
                      onSnooze: (days) => _snoozeTask(task, days),
                      onSkip: () => _skipTask(task),
                    );
                  },
                ),
              ],
              if (completedEarly.isNotEmpty) ...[
                const SizedBox(height: 16),
                _buildCollapsibleCompletedEarlySection(theme, completedEarly),
              ],
              if (!hasContent)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(context.l10n.careScheduleEmpty),
                  ),
                ),

              // Recent health events section
              if (_recentSymptoms.isNotEmpty) ...[
                const SizedBox(height: 24),
                _buildSectionHeader(theme, context.l10n.symptomLoggerRecentEvents, Colors.purple),
                ..._recentSymptoms.take(5).map(_buildSymptomEventTile),
              ],
              const SizedBox(height: 32),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSymptomEventTile(SymptomLogEntry entry) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.purple.withValues(alpha: 0.15),
          child: const Icon(Icons.healing, color: Colors.purple, size: 20),
        ),
        title: Text(
          entry.symptomTypes.map((t) => t.label(context)).join(', '),
          style: theme.textTheme.bodyMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${entry.severity.label(context)} • ${_formatDate(entry.createdAt)}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: entry.resolved
            ? const Icon(Icons.check_circle, color: Colors.green, size: 18)
            : const Icon(Icons.circle_outlined, color: Colors.orange, size: 18),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final services = AppScope.of(context).services;
    return services.dateFormatter.formatShort(date);
  }

  Widget _buildSectionHeader(ThemeData theme, String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 20,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCollapsibleCompletedEarlySection(
    ThemeData theme,
    List<CareTask> tasks,
  ) {
    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: () => setState(() => _completedEarlyExpanded = !_completedEarlyExpanded),
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.grey,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.careScheduleCompletedSection,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                    ),
                  ),
                ),
                Icon(
                  _completedEarlyExpanded ? Icons.expand_less : Icons.expand_more,
                  color: Colors.grey,
                ),
              ],
            ),
          ),
        ),
        if (_completedEarlyExpanded) ...[
          const SizedBox(height: 4),
          ...tasks.map(
            (task) {
              final roomCtx = _taskRoomContext[task.plantId];
              return CareTaskCard(
                task: task,
                roomName: roomCtx?.name,
                roomEnvironmentSummary: roomCtx?.environment,
                onDone: () => _completeTask(task),
                onSnooze: (days) => _snoozeTask(task, days),
                onSkip: () => _skipTask(task),
              );
            },
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildFilters(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: DropdownButton<String?>(
              value: _selectedPlantId,
              isExpanded: true,
              hint: Text(context.l10n.careScheduleAllPlants),
              items: [
                DropdownMenuItem<String?>(
                  child: Text(context.l10n.careScheduleAllPlants),
                ),
                ..._plantNames.map((name) {
                  final id = _tasks
                      .firstWhere(
                        (t) => t.plantName == name,
                        orElse: () => _tasks.first,
                      )
                      .plantId;
                  return DropdownMenuItem<String?>(
                    value: id,
                    child: Text(name),
                  );
                }),
              ],
              onChanged: (value) {
                setState(() => _selectedPlantId = value);
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButton<CareTaskType?>(
              value: _selectedTaskType,
              isExpanded: true,
              hint: Text(context.l10n.careScheduleAllTypes),
              items: [
                DropdownMenuItem<CareTaskType?>(
                  child: Text(context.l10n.careScheduleAllTypes),
                ),
                ..._tasks.map((task) => task.taskType).toSet().map((type) {
                  final task = _tasks.firstWhere((candidate) => candidate.taskType == type);
                  final label = task.alertMetricName == null
                      ? type.label
                      : context.l10n.careScheduleMetricAlert(task.alertMetricName!);
                  return DropdownMenuItem<CareTaskType?>(
                    value: type,
                    child: Text(label),
                  );
                }),
              ],
              onChanged: (value) {
                setState(() => _selectedTaskType = value);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _completeTask(CareTask task) async {
    try {
      await _usecases.completeTask(task: task);
    } catch (e) {
      if (!mounted) return;
      debugPrint('Failed to complete care task: $e');
      _showActionError();
      return;
    }
    if (!mounted) return;

    // Show confirmation SnackBar with next-due info
    // The next due date is always today + effectiveIntervalDays after completion
    final daysUntilNext = task.effectiveIntervalDays;
    final message = context.l10n.careScheduleCompletionSnackbar(
      task.alertMetricName == null ? task.taskType.label : context.l10n.careScheduleMetricAlert(task.alertMetricName!),
      daysUntilNext,
    );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );

    await _load();
  }

  Future<void> _snoozeTask(CareTask task, int days) async {
    try {
      await _usecases.snoozeTask(task: task, days: days);
    } catch (e) {
      if (!mounted) return;
      debugPrint('Failed to snooze care task: $e');
      _showActionError();
      return;
    }
    if (!mounted) return;
    await _load();
  }

  Future<void> _skipTask(CareTask task) async {
    try {
      await _usecases.skipTask(task: task);
    } catch (e) {
      if (!mounted) return;
      debugPrint('Failed to skip care task: $e');
      _showActionError();
      return;
    }
    if (!mounted) return;
    await _load();
  }

  void _showActionError() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.generalFailureMessage)),
    );
  }
}
