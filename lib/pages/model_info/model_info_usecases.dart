import 'package:openplants/pages/model_info/model_info_item_entity.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_downloader.dart';
import 'package:openplants/pages/plant_identification/classifier/plant_model_store.dart';
import 'package:openplants/pages/model_info/model_info_repository.dart';

/// Business logic for the model info feature.
class ModelInfoUseCase {
  final ModelInfoRepository _repository;

  const ModelInfoUseCase({required this._repository});

  Future<ModelInfoItem> getModelInfo() => _repository.getModelInfo();

  Future<PlantModelInstallation> downloadModel({
    required PlantModelDownloadCancellation cancellation,
    required void Function(PlantModelDownloadProgress) onProgress,
  }) {
    return _repository.downloadModel(cancellation: cancellation, onProgress: onProgress);
  }

  Future<void> removeModel() => _repository.removeModel();
}
