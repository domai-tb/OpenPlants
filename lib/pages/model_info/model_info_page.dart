import 'package:material_ui/material_ui.dart';

import 'package:openplants/core/app_scope.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/model_info/model_info_item_entity.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_downloader.dart';

/// Displays model metadata and manages the user-installed model.
class ModelInfoPage extends StatefulWidget {
  const ModelInfoPage({super.key});

  @override
  State<ModelInfoPage> createState() => _ModelInfoPageState();
}

class _ModelInfoPageState extends State<ModelInfoPage> {
  late Future<ModelInfoItem> _future;
  bool _busy = false;
  PlantModelDownloadCancellation? _cancellation;
  PlantModelDownloadProgress? _progress;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _future = AppScope.of(context).services.modelInfo.getModelInfo();
  }

  @override
  void dispose() {
    _cancellation?.cancel();
    super.dispose();
  }

  void _refresh() {
    setState(() {
      _future = AppScope.of(context).services.modelInfo.getModelInfo();
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _downloadModel() async {
    final cancellation = PlantModelDownloadCancellation();
    setState(() {
      _busy = true;
      _cancellation = cancellation;
      _progress = null;
    });
    try {
      await AppScope.of(context).services.modelInfo.downloadModel(
        cancellation: cancellation,
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
      );
      if (!mounted) return;
      _refresh();
      _showMessage(context.l10n.modelDownloadSucceeded);
    } on PlantModelDownloadCancelled {
      if (mounted) _showMessage(context.l10n.modelDownloadCancelled);
    } catch (error) {
      debugPrint('Model download failed: $error');
      if (mounted) _showMessage(context.l10n.modelDownloadFailed);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _cancellation = null;
          _progress = null;
        });
      }
    }
  }

  Future<void> _removeModel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.modelRemoveConfirmationTitle),
        content: Text(context.l10n.modelRemoveConfirmationBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(context.l10n.cancel)),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(context.l10n.modelRemove)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await AppScope.of(context).services.modelInfo.removeModel();
      if (!mounted) return;
      _refresh();
      _showMessage(context.l10n.modelRemoveSucceeded);
    } catch (error) {
      debugPrint('Model removal failed: $error');
      if (mounted) _showMessage(context.l10n.modelRemoveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(context.l10n.modelInformationTitle),
        backgroundColor: theme.colorScheme.surface,
        actions: _cancellation == null
            ? null
            : [
                IconButton(
                  onPressed: _cancellation!.cancel,
                  tooltip: context.l10n.modelCancelDownload,
                  icon: const Icon(Icons.close),
                ),
              ],
      ),
      body: FutureBuilder<ModelInfoItem>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(context.l10n.unexpectedError, textAlign: TextAlign.center),
              ),
            );
          }

          final info = snapshot.data!;
          final progress = _progress;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(info.name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Chip(label: Text(info.isInstalled ? context.l10n.modelInstalledStatus : context.l10n.modelMissingStatus)),
              if (info.sourceRevision != null)
                _InfoTile(label: context.l10n.modelSourceRevision, value: info.sourceRevision!),
              if (info.isInstalled && info.sourceRevision == null && info.fingerprint != null)
                _InfoTile(label: context.l10n.modelPackageFingerprint, value: info.fingerprint!),
              _InfoTile(label: context.l10n.modelLicense, value: info.license),
              const SizedBox(height: 20),
              Text(context.l10n.modelTechnicalDetails, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              _InfoTile(label: context.l10n.modelInputDimensions, value: '${info.inputSize} pixels'),
              _InfoTile(label: context.l10n.modelLabelCount, value: '${info.labelCount}'),
              const SizedBox(height: 20),
              if (info.confidenceDescription.isNotEmpty) ...[
                Text(context.l10n.modelConfidenceBehavior, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(context.l10n.modelConfidenceDescription, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 20),
              ],
              Text(context.l10n.modelSource, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              SelectableText(info.url),
              const SizedBox(height: 8),
              Text(context.l10n.modelDownloadHelp, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              if (!_busy)
                FilledButton.icon(
                  onPressed: _downloadModel,
                  icon: const Icon(Icons.download),
                  label: Text(info.isInstalled ? context.l10n.modelReplace : context.l10n.modelDownload),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.modelDownloadProgress),
                    if (progress != null) ...[
                      Text(progress.fileName),
                      LinearProgressIndicator(
                        value: progress.fileBytesTotal == null || progress.fileBytesTotal == 0
                            ? null
                            : progress.fileBytesReceived / progress.fileBytesTotal!,
                      ),
                    ] else
                      const LinearProgressIndicator(),
                  ],
                ),
              if (info.isInstalled)
                TextButton.icon(
                  onPressed: _busy ? null : _removeModel,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(context.l10n.modelRemove),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;

  const _InfoTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          Text(value, softWrap: true, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
