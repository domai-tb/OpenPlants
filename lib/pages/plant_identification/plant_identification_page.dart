import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/plant_identification/classifier/classification_result.dart';
import 'package:openplants/pages/model_info/model_info_page.dart';
import 'package:openplants/pages/model_info/model_info_usecases.dart';
import 'package:openplants/pages/more/more_settings_page.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_classifier_usecases.dart';
import 'package:openplants/pages/plant_identification/identification_state.dart';
import 'package:openplants/pages/plant_identification/widgets/green_dot_lattice_overlay.dart';
import 'package:openplants/pages/plant_identification/widgets/species_result_card.dart';
import 'package:openplants/pages/species_library/species_library_item_entity.dart';
import 'package:openplants/pages/species_library/species_library_usecases.dart';
import 'package:openplants/pages/species_library/species_detail_page.dart';
import 'package:openplants/widgets/inline_camera_preview.dart';

class PlantIdentificationPage extends StatefulWidget {
  const PlantIdentificationPage({super.key});

  @override
  State<PlantIdentificationPage> createState() => _PlantIdentificationPageState();

  /// Opens the plant identification flow as a full-screen modal bottom sheet.
  static Future<void> showAsModal(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const PlantIdentificationPage(),
    );
  }
}

class _PlantIdentificationPageState extends State<PlantIdentificationPage> {
  late PlantClassifierUsecases _usecases;
  late SpeciesLibraryUsecases _speciesUsecases;
  late ModelInfoUseCase _modelInfo;
  bool _wired = false;
  bool _modelStatusLoaded = false;
  bool _modelInstalled = false;

  IdentificationState _state = const IdentificationIdle();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wired) return;
    final services = AppScope.of(context).services;
    _usecases = services.plantIdentification;
    _speciesUsecases = services.speciesLibrary;
    _modelInfo = services.modelInfo;
    _wired = true;
    unawaited(_refreshModelStatus());
  }

  Future<void> _onCaptured(Uint8List imageBytes) async {
    if (!mounted) return;
    await _startIdentification(imageBytes);
  }

  Future<void> _startIdentification(Uint8List imageBytes) async {
    setState(() {
      _state = IdentificationIdentifying(imageBytes: imageBytes);
    });

    try {
      final result = await _usecases.classifyImage(imageBytes);
      if (!mounted) return;
      setState(() {
        _state = IdentificationResult(imageBytes: imageBytes, result: result);
      });
    } catch (e) {
      if (!mounted) return;
      debugPrint('Plant identification failed: $e');
      setState(() {
        _state = IdentificationError(message: context.l10n.plantIdIdentificationFailed);
      });
    }
  }

  void _retake() {
    setState(() {
      _state = const IdentificationIdle();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = AppScope.of(context).settings;

    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 20, right: 20, top: 10),
                child: Row(
                  children: [
                    Expanded(child: Text(context.l10n.plantIdentificationTitle, style: theme.textTheme.displayMedium)),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(child: _buildContent(theme, settings.settings.plantIdentificationEnabled)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _refreshModelStatus() async {
    try {
      final info = await _modelInfo.getModelInfo();
      if (!mounted) return;
      setState(() {
        _modelInstalled = info.isInstalled;
        _modelStatusLoaded = true;
      });
    } catch (error) {
      debugPrint('Failed to check plant model status: $error');
      if (!mounted) return;
      setState(() {
        _modelInstalled = false;
        _modelStatusLoaded = true;
      });
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MoreSettingsPage()));
    if (mounted) await _refreshModelStatus();
  }

  Future<void> _openModelInfo() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ModelInfoPage()));
    if (mounted) await _refreshModelStatus();
  }

  Widget _buildSetup(ThemeData theme, {required bool disabled}) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(disabled ? Icons.lock_outline : Icons.download_for_offline_outlined, size: 56),
            const SizedBox(height: 16),
            Text(
              disabled ? context.l10n.plantIdDisabledTitle : context.l10n.plantIdModelMissingTitle,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              disabled ? context.l10n.plantIdDisabledDescription : context.l10n.plantIdModelMissingDescription,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (disabled)
              FilledButton.icon(
                onPressed: _openSettings,
                icon: const Icon(Icons.settings),
                label: Text(context.l10n.plantIdOpenSettings),
              )
            else
              FilledButton.icon(
                onPressed: _openModelInfo,
                icon: const Icon(Icons.download),
                label: Text(context.l10n.plantIdDownloadModel),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(ThemeData theme, bool enabled) {
    if (!enabled) return _buildSetup(theme, disabled: true);
    if (!_modelStatusLoaded) return const Center(child: CircularProgressIndicator());
    if (!_modelInstalled) return _buildSetup(theme, disabled: false);

    return switch (_state) {
      IdentificationIdle() => InlineCameraPreview(onCaptured: _onCaptured),
      IdentificationIdentifying(:final imageBytes) => _buildImageWithOverlay(theme, imageBytes, showLattice: true),
      IdentificationResult(:final imageBytes, :final result) => _buildResultView(theme, imageBytes, result),
      IdentificationError(:final message) => _buildErrorView(theme, message),
    };
  }

  Widget _buildImageWithOverlay(ThemeData theme, Uint8List imageBytes, {required bool showLattice}) {
    return Column(
      children: [
        Expanded(
          flex: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(imageBytes, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
                  if (showLattice) ...[
                    Positioned.fill(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                        child: Container(color: Colors.black.withValues(alpha: 0.15)),
                      ),
                    ),
                    const Positioned.fill(child: GreenDotLatticeOverlay(isVisible: true)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultView(ThemeData theme, Uint8List imageBytes, ClassificationResult result) {
    final predictions = result.predictions;

    return Column(
      children: [
        // Captured image
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(imageBytes, height: 200, width: double.infinity, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 16),
        // Results header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Text(context.l10n.plantIdResults, style: theme.textTheme.titleLarge),
              const Spacer(),
              TextButton.icon(
                onPressed: _retake,
                icon: const Icon(Icons.camera_alt),
                label: Text(context.l10n.plantIdRetake),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Results list
        Expanded(
          child: predictions.isEmpty
              ? Center(
                  child: Text(
                    context.l10n.plantIdCouldNotIdentify,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(left: 20, right: 20),
                  itemCount: predictions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    return SpeciesResultCard(
                      prediction: predictions[index],
                      isTopResult: index == 0,
                      topResultLabel: context.l10n.plantIdBestMatch,
                    );
                  },
                ),
        ),
        // Species detail button for top result
        if (predictions.isNotEmpty) _buildSpeciesDetailButton(theme, predictions.first.name),
      ],
    );
  }

  Widget _buildSpeciesDetailButton(ThemeData theme, String scientificName) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: FutureBuilder<SpeciesEntity?>(
        future: _speciesUsecases.speciesForIdentifiedPlant(scientificName),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 48,
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            );
          }

          if (snapshot.hasError) {
            debugPrint('Species lookup failed: ${snapshot.error}');
            return const SizedBox.shrink();
          }

          final species = snapshot.data;
          if (species == null) return const SizedBox.shrink();

          return SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _openSpeciesDetail(species),
              icon: const Icon(Icons.menu_book),
              label: Text(context.l10n.speciesLibraryViewDetails),
            ),
          );
        },
      ),
    );
  }

  void _openSpeciesDetail(SpeciesEntity species) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SpeciesDetailPage(species: species)));
  }

  Widget _buildErrorView(ThemeData theme, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(message, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _retake,
              icon: const Icon(Icons.refresh),
              label: Text(context.l10n.plantIdTryAgain),
            ),
          ],
        ),
      ),
    );
  }
}
