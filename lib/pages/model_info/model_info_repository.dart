import 'package:openplants/pages/model_info/model_info_datasource.dart';
import 'package:openplants/pages/model_info/model_info_item_entity.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_downloader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';

/// Repository mapping raw JSON from the datasource to [ModelInfoItem] entities.
class ModelInfoRepository {
  final ModelInfoDatasource _datasource;

  const ModelInfoRepository({required this._datasource});

  /// Returns the model metadata as a [ModelInfoItem].
  Future<ModelInfoItem> getModelInfo() async {
    final json = await _datasource.loadModelMeta();
    return ModelInfoItem.fromJson(json);
  }

  Future<PlantModelInstallation> downloadModel({
    required PlantModelDownloadCancellation cancellation,
    required void Function(PlantModelDownloadProgress) onProgress,
  }) {
    return _datasource.downloadModel(cancellation: cancellation, onProgress: onProgress);
  }

  Future<void> removeModel() => _datasource.removeModel();
}
