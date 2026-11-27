class Game {
  const Game({
    required this.week,
    required this.away,
    required this.home,
    this.spread,
    this.awayScore,
    this.homeScore,
    this.note,
    this.kickoff,
  });

  final int week;
  final String away;
  final String home;

  /// Spread from the away team's side. Negative means the away team is favored.
  /// Null means the line has not been posted.
  final double? spread;

  final int? awayScore;
  final int? homeScore;
  final String? note;

  /// Kickoff time when known. Used only as a sort tiebreaker.
  final DateTime? kickoff;

  bool get isFinal => awayScore != null && homeScore != null;
}

class SpreadSource {
  const SpreadSource({required this.source, required this.updated});

  final String source;

  /// Display time the lines were pulled, e.g. 'Oct 20, 3:48 PM ET'.
  final String updated;

  String get label => 'Spreads from $source, updated $updated';
}
