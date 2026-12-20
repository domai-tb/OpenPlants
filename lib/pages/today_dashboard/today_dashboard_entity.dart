/// Aggregate data for the today dashboard.
class DashboardData {
  final int alivePlantCount;
  final int deadPlantCount;

  const DashboardData({required this.alivePlantCount, this.deadPlantCount = 0});

  /// Whether the user's plant collection has no alive plants.
  bool get isEmpty => alivePlantCount == 0;
}
