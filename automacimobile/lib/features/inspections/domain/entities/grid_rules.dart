import '../../../vehicles/domain/entities/vehicle.dart';
import 'inspection.dart';

/// Règles de calcul de la grille Automa Check (miroir du serveur, qui reste
/// seul juge : ces fonctions servent à l'affichage et au mode démonstration).
class GridRules {
  const GridRules._();

  /// Nombre de points de la grille de référence.
  static const int totalPoints = 120;

  /// Score = arrondi de 100 × (ok + 0,5 × à surveiller) / nombre de points.
  static int score(Iterable<PointEntry> entries, {int total = totalPoints}) {
    if (total <= 0) return 0;
    var points = 0.0;
    for (final entry in entries) {
      if (entry.result == PointResult.ok) points += 1;
      if (entry.result == PointResult.aSurveiller) points += 0.5;
    }
    return (100 * points / total).round().clamp(0, 100);
  }

  /// Nombre de points encore « non vérifiés » (ou jamais saisis).
  static int remaining(List<GridSection> template, Map<String, PointEntry> grid) {
    var count = 0;
    for (final section in template) {
      for (final point in section.points) {
        final result = grid[point.code]?.result ?? PointResult.nonVerifie;
        if (result == PointResult.nonVerifie) count++;
      }
    }
    return count;
  }

  /// La signature exige une grille sans aucun point « non vérifié ».
  static bool isComplete(List<GridSection> template, Map<String, PointEntry> grid) =>
      template.isNotEmpty && remaining(template, grid) == 0;

  /// Note sur 100 de chaque rubrique.
  static List<SectionScore> sectionScores(
    List<GridSection> template,
    Map<String, PointEntry> grid,
  ) =>
      [
        for (final section in template)
          SectionScore(
            key: section.key,
            label: section.label,
            score: score(
              [for (final p in section.points) grid[p.code] ?? const PointEntry()],
              total: section.points.length,
            ),
          ),
      ];

  /// Appréciation affichée à côté du score.
  static String scoreLabel(int score) {
    if (score >= 90) return 'Excellent état';
    if (score >= 75) return 'Bon état';
    if (score >= 60) return 'État correct';
    return 'Points à traiter';
  }

  /// Rang de l'étape en cours dans la frise : la première non faite
  /// (`steps.length` si tout est fait).
  static int currentStep(List<TimelineStep> steps) {
    final index = steps.indexWhere((s) => !s.done);
    return index < 0 ? steps.length : index;
  }

  /// Avancement de la frise, de 0 à 1.
  static double progress(List<TimelineStep> steps) =>
      steps.isEmpty ? 0 : steps.where((s) => s.done).length / steps.length;
}
