import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:openplants/pages/symptom_logger/symptom_logger_datasource.dart';
import 'package:openplants/pages/symptom_logger/symptom_logger_item_entity.dart';

/// Repository for symptom logger domain operations.
///
/// Maps data source CRUD to domain operations and handles ID generation.
class SymptomLoggerRepository {
  final SymptomLoggerDataSource _dataSource;
  final Uuid _uuid;

  SymptomLoggerRepository({required SymptomLoggerDataSource dataSource})
      : _dataSource = dataSource,
        _uuid = const Uuid();

  /// Returns all symptom entries for a plant, newest first.
  Future<List<SymptomLogEntry>> getAllByPlant(String plantId) => _dataSource.getAllByPlant(plantId);

  /// Returns all symptom entries across all plants, newest first.
  Future<List<SymptomLogEntry>> getAllEntries() => _dataSource.loadAllEntries();

  /// Creates a new symptom entry with a generated ID.
  Future<SymptomLogEntry> logSymptom(SymptomLogEntry entry) async {
    final newEntry = entry.copyWith(id: _uuid.v4(), createdAt: DateTime.now());
    await _dataSource.save(newEntry);
    return newEntry;
  }

  /// Updates an existing symptom entry.
  Future<void> updateEntry(SymptomLogEntry entry) => _dataSource.update(entry);

  /// Deletes a symptom entry by ID and its photo file.
  Future<void> deleteEntry(String id) async {
    final all = await _dataSource.loadAllEntries();
    final entry = all.where((e) => e.id == id).firstOrNull;

    await _dataSource.delete(id);
    if (entry?.photoPath != null) {
      await _deletePhotoBestEffort(entry!.photoPath!);
    }
  }

  /// Deletes a photo file that is no longer referenced by an entry.
  Future<void> deletePhoto(String photoPath) => _deletePhotoBestEffort(photoPath);

  /// Marks a symptom entry as resolved.
  Future<void> markResolved(String id) async {
    final all = await _dataSource.loadAllEntries();
    final index = all.indexWhere((e) => e.id == id);
    if (index == -1) {
      throw Exception('SymptomLogEntry not found: $id');
    }
    final resolved = all[index].copyWith(
      resolved: true,
      resolvedAt: DateTime.now(),
    );
    await _dataSource.update(resolved);
  }

  // --- Draft support ---

  /// Saves form progress as a draft for a specific plant.
  Future<void> saveDraft(String plantId, Map<String, dynamic> draft) => _dataSource.saveDraft(plantId, draft);

  /// Loads the draft for a specific plant, or null if none exists.
  Future<Map<String, dynamic>?> getDraft(String plantId) => _dataSource.getDraft(plantId);

  /// Deletes the draft for a specific plant.
  Future<void> deleteDraft(String plantId) => _dataSource.deleteDraft(plantId);

  /// Delete all symptom entries for a specific plant.
  ///
  /// Removes metadata, then deletes entry photos and the draft photo.
  Future<void> deleteEntriesForPlant(String plantId) async {
    final all = await _dataSource.loadAllEntries();
    final plantEntries = all.where((e) => e.plantId == plantId).toList();
    final draftPhoto = (await _dataSource.getDraft(plantId))?['photoPath'];

    await _dataSource.deleteForPlant(plantId);

    for (final entry in plantEntries) {
      if (entry.photoPath != null) {
        await _deletePhotoBestEffort(entry.photoPath!);
      }
    }
    if (draftPhoto is String) {
      await _deletePhotoBestEffort(draftPhoto);
    }
  }

  Future<void> _deletePhotoBestEffort(String photoPath) async {
    try {
      final file = File(photoPath);
      if (file.existsSync()) {
        await file.delete();
      }
    } catch (error) {
      debugPrint('Failed to delete symptom photo "$photoPath": $error');
    }
  }
}
