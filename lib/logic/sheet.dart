import '../data/game.dart';
import '../data/schedule.dart';
import '../data/season.dart';
import '../data/teams.dart';

enum WeekPhase { past, current, future }

class TeamResultLine {
  const TeamResultLine({
    required this.won,
    this.tied = false,
    required this.teamScore,
    required this.opponentScore,
    required this.place,
  });

  final bool won;
  final bool tied;
  final int teamScore;
  final int opponentScore;

  /// "home", or the nickname of the stadium's team.
  final String place;

  String get label {
    final mark = tied ? 'T' : (won ? 'W' : 'L');
    return '$mark $teamScore-$opponentScore at $place';
  }
}

class TeamSnapshot {
  const TeamSnapshot({
    required this.wins,
    required this.losses,
    this.ties = 0,
    required this.recent,
  });

  final int wins;
  final int losses;
  final int ties;

  /// Most recent game first. At most two.
  final List<TeamResultLine> recent;

  String get record => ties == 0 ? '($wins-$losses)' : '($wins-$losses-$ties)';
}

WeekPhase weekPhase(int week) {
  if (week < currentWeek) return WeekPhase.past;
  if (week == currentWeek) return WeekPhase.current;
  return WeekPhase.future;
}

List<Game> gamesForWeek(int week) {
  return [
    for (final game in schedule)
      if (game.week == week) game,
  ];
}

/// Record and last two finals from weeks strictly before [week].
TeamSnapshot snapshotEnteringWeek(String code, int week) {
  final played =
      <({int week, bool atHome, String home, int teamScore, int oppScore})>[];
  for (final game in schedule) {
    if (game.week >= week || !game.isFinal) continue;
    final atHome = game.home == code;
    if (!atHome && game.away != code) continue;
    final teamScore = atHome ? game.homeScore! : game.awayScore!;
    final oppScore = atHome ? game.awayScore! : game.homeScore!;
    played.add((
      week: game.week,
      atHome: atHome,
      home: game.home,
      teamScore: teamScore,
      oppScore: oppScore,
    ));
  }
  played.sort((a, b) => b.week.compareTo(a.week));

  var wins = 0;
  var losses = 0;
  var ties = 0;
  for (final game in played) {
    if (game.teamScore == game.oppScore) {
      ties++;
    } else if (game.teamScore > game.oppScore) {
      wins++;
    } else {
      losses++;
    }
  }

  final recent = [
    for (final game in played.take(2))
      TeamResultLine(
        won: game.teamScore > game.oppScore,
        tied: game.teamScore == game.oppScore,
        teamScore: game.teamScore,
        opponentScore: game.oppScore,
        place: game.atHome ? 'home' : nicknameOf(game.home),
      ),
  ];
  return TeamSnapshot(wins: wins, losses: losses, ties: ties, recent: recent);
}

Set<String> teamsUsedBefore(int week, Map<int, String> picks) {
  return {
    for (final entry in picks.entries)
      if (entry.key < week) entry.value,
  };
}

/// Every game of [week] is listed. A game whose teams were both picked in an
/// earlier week stays on the sheet, grayed out at the bottom.
List<Game> visibleGames(int week, Map<int, String> picks) {
  return gamesForWeek(week);
}

/// True when both teams were picked in an earlier week.
bool gameBothTeamsUsed(Game game, Set<String> used) {
  return used.contains(game.away) && used.contains(game.home);
}

bool teamIsUsed(String code, int week, Map<int, String> picks) {
  return teamsUsedBefore(week, picks).contains(code);
}

List<int> weeksStillOpen(Map<int, String> picks) {
  return [
    for (var week = 1; week < currentWeek; week++)
      if (!picks.containsKey(week)) week,
  ];
}

bool isCaughtUp(Map<int, String> picks) => weeksStillOpen(picks).isEmpty;

/// Weeks before [week] that still have no pick.
List<int> weeksMissingBefore(int week, Map<int, String> picks) {
  return [
    for (var earlier = 1; earlier < week; earlier++)
      if (!picks.containsKey(earlier)) earlier,
  ];
}

/// Past and current weeks open only after every earlier week has a pick.
/// Future weeks stay look-only.
bool weekAcceptsPicks(int week, Map<int, String> picks) {
  if (weekPhase(week) == WeekPhase.future) return false;
  return weeksMissingBefore(week, picks).isEmpty;
}

/// A final game in the open week stays locked. Past finals stay editable.
bool gameAcceptsPicks(Game game, Map<int, String> picks) {
  if (!weekAcceptsPicks(game.week, picks)) return false;
  if (weekPhase(game.week) == WeekPhase.current && game.isFinal) return false;
  return true;
}

bool canPickTeam(Game game, String code, Map<int, String> picks) {
  if (code != game.away && code != game.home) return false;
  if (!gameAcceptsPicks(game, picks)) return false;
  if (teamIsUsed(code, game.week, picks)) return false;
  return true;
}

/// Only a closed current week, or a final game in the open week, is dimmed.
/// Earlier and future weeks stay readable so the slate can be looked through.
/// A game whose teams were both used in earlier weeks is always grayed out.
bool cardIsDimmed(Game game, Map<int, String> picks) {
  if (gameBothTeamsUsed(game, teamsUsedBefore(game.week, picks))) return true;
  if (weekPhase(game.week) != WeekPhase.current) return false;
  return !gameAcceptsPicks(game, picks);
}

/// Why a tap on [week] cannot be saved, or null when the week is open.
String? selectBlockedMessage(int week, Map<int, String> picks) {
  final missing = weeksMissingBefore(week, picks);
  if (missing.isNotEmpty) {
    final list = missing.map((openWeek) => 'Week $openWeek').join(', ');
    return "You haven't picked for $list yet.";
  }
  if (weekPhase(week) == WeekPhase.future) {
    return 'Week $week — look only, not open for picks.';
  }
  return null;
}

/// An existing pick can be cleared on a past or current week, even if an
/// earlier week was cleared later. A final game in the open week stays locked.
bool canClearPick(Game game, String code, Map<int, String> picks) {
  if (picks[game.week] != code) return false;
  if (weekPhase(game.week) == WeekPhase.future) return false;
  if (weekPhase(game.week) == WeekPhase.current && game.isFinal) return false;
  return true;
}

/// Picking [team] in [week] replaces that week and drops any later pick of the
/// same team. A later pick of the opponent stays.
Map<int, String> picksAfterSelecting({
  required Map<int, String> picks,
  required int week,
  required String team,
}) {
  final next = Map<int, String>.from(picks);
  next[week] = team;
  next.removeWhere((laterWeek, picked) => laterWeek > week && picked == team);
  return next;
}

/// Drop just this week's pick. Later picks stay.
Map<int, String> picksAfterClearingWeek(Map<int, String> picks, int week) {
  final next = Map<int, String>.from(picks);
  next.remove(week);
  return next;
}

/// The favored team, or null when the game has no line.
/// A pick'em (spread 0) treats the home team as the favorite.
String? favoredTeam(Game game) {
  final spread = game.spread;
  if (spread == null) return null;
  // Pick'em (0) and a positive away spread both favor the home team.
  return spread < 0 ? game.away : game.home;
}

/// The underdog, or null when the game has no line.
/// A pick'em (spread 0) treats the away team as the underdog.
String? underdogTeam(Game game) {
  final spread = game.spread;
  if (spread == null) return null;
  return spread < 0 ? game.home : game.away;
}

/// The current pick floats first, then starred matchups, same as before.
/// Inside the floated block and below it, unused favorites sort first
/// (largest line first), then games whose favorite is used but the
/// underdog is not (smallest line first), then games with no line.
/// A pick'em uses home as the favorite and away as the underdog, so
/// spread 0 falls to the bottom of group A or the top of group B.
/// In [currentWeek] only, finished (locked) games sink below still-open
/// games in the same float block, keeping the same A/B/no-line order.
/// A current-week final still floats if it is the current pick or
/// starred. Other weeks leave finished games in place.
/// Games where both teams are already used always go last, below every
/// other game, even when starred or a current-week final. Among them,
/// lined games come first, largest line first, then games with no line.
/// Ties break by kickoff, then away nickname, then original order.
List<Game> orderedGames(
  List<Game> games, {
  required Set<String> used,
  String? pick,
  Set<String> favorites = const {},
}) {
  final indexed = [
    for (var i = 0; i < games.length; i++) (game: games[i], index: i),
  ];
  indexed.sort(
    (a, b) => _compareMatchups(
      a.game,
      b.game,
      used,
      pick,
      favorites,
      a.index,
      b.index,
    ),
  );
  return [for (final item in indexed) item.game];
}

/// 0 = this week's pick, 1 = a starred team, 2 = everyone else.
int _floatRank(Game game, String? pick, Set<String> favorites) {
  if (pick != null && (game.away == pick || game.home == pick)) return 0;
  if (favorites.contains(game.away) || favorites.contains(game.home)) {
    return 1;
  }
  return 2;
}

enum _MatchupGroup { favoriteUnused, underdogUnused, noSpread, bothUsed }

_MatchupGroup _matchupGroup(Game game, Set<String> used) {
  final favorite = favoredTeam(game);
  final underdog = underdogTeam(game);
  if (favorite == null || underdog == null) return _MatchupGroup.noSpread;
  if (!used.contains(favorite)) return _MatchupGroup.favoriteUnused;
  if (!used.contains(underdog)) return _MatchupGroup.underdogUnused;
  return _MatchupGroup.bothUsed;
}

/// Current-week finals are locked and sink below still-open games.
bool _sinkFinishedCurrentWeek(Game game) {
  return game.week == currentWeek && game.isFinal;
}

int _compareMatchups(
  Game a,
  Game b,
  Set<String> used,
  String? pick,
  Set<String> favorites,
  int aIndex,
  int bIndex,
) {
  final aBothUsed = gameBothTeamsUsed(a, used);
  final bBothUsed = gameBothTeamsUsed(b, used);
  if (aBothUsed != bBothUsed) return aBothUsed ? 1 : -1;
  if (aBothUsed && bBothUsed) {
    final aLined = a.spread != null;
    final bLined = b.spread != null;
    if (aLined != bLined) return aLined ? -1 : 1;
    if (aLined && bLined) {
      final bySpread = b.spread!.abs().compareTo(a.spread!.abs());
      if (bySpread != 0) return bySpread;
    }
    return _compareKickoffThenAway(a, b, aIndex, bIndex);
  }
  final byFloat = _floatRank(
    a,
    pick,
    favorites,
  ).compareTo(_floatRank(b, pick, favorites));
  if (byFloat != 0) return byFloat;
  final aSink = _sinkFinishedCurrentWeek(a);
  final bSink = _sinkFinishedCurrentWeek(b);
  if (aSink != bSink) return aSink ? 1 : -1;
  final aGroup = _matchupGroup(a, used);
  final bGroup = _matchupGroup(b, used);
  final byGroup = aGroup.index.compareTo(bGroup.index);
  if (byGroup != 0) return byGroup;
  switch (aGroup) {
    case _MatchupGroup.favoriteUnused:
      final bySpread = b.spread!.abs().compareTo(a.spread!.abs());
      if (bySpread != 0) return bySpread;
    case _MatchupGroup.underdogUnused:
      final bySpread = a.spread!.abs().compareTo(b.spread!.abs());
      if (bySpread != 0) return bySpread;
    case _MatchupGroup.noSpread:
    case _MatchupGroup.bothUsed:
      break;
  }
  return _compareKickoffThenAway(a, b, aIndex, bIndex);
}

int _compareKickoffThenAway(Game a, Game b, int aIndex, int bIndex) {
  final aKickoff = a.kickoff;
  final bKickoff = b.kickoff;
  if (aKickoff != null && bKickoff != null) {
    final byKickoff = aKickoff.compareTo(bKickoff);
    if (byKickoff != 0) return byKickoff;
  }
  final byAway = nicknameOf(a.away).compareTo(nicknameOf(b.away));
  if (byAway != 0) return byAway;
  return aIndex.compareTo(bIndex);
}

String weekInstruction(int week, Map<int, String> picks) {
  switch (weekPhase(week)) {
    case WeekPhase.past:
      if (picks.containsKey(week)) return '';
      final blocked = selectBlockedMessage(week, picks);
      if (blocked != null) return blocked;
      return 'Enter the team you picked for Week $week';
    case WeekPhase.current:
      if (isCaughtUp(picks)) return '';
      final through = currentWeek - 1;
      return 'Week $currentWeek stays closed until Weeks 1–$through are filled in.';
    case WeekPhase.future:
      if (gamesForWeek(week).isEmpty) {
        return futureWeekInstruction(week, posted: false);
      }
      return selectBlockedMessage(week, picks)!;
  }
}

String futureWeekInstruction(int week, {required bool posted}) {
  if (!posted) {
    return "Matchups and spreads for Week $week aren't posted yet. "
        "You can look ahead, but there's nothing to pick.";
  }
  return 'Week $week — look only, not open for picks.';
}

String stillOpenLine(Map<int, String> picks) {
  final weeks = weeksStillOpen(picks);
  if (weeks.isEmpty) return '';
  return 'Still open: ${weeks.map((week) => 'Week $week').join(', ')}';
}

const String bothUsedMessage =
    'Both teams in every remaining game have already been used.';

const String usedFooter =
    "A team you've already used can't be picked again. "
    'A game where both teams are used is shown grayed out at the bottom.';

bool showUsedFooter(int week, Map<int, String> picks) {
  return teamsUsedBefore(week, picks).isNotEmpty;
}

bool everyRemainingGameHidden(int week, Map<int, String> picks) {
  final games = gamesForWeek(week);
  return games.isNotEmpty && visibleGames(week, picks).isEmpty;
}

/// No line is blank. Zero is PK. Every other number keeps its sign.
String formatSpread(double? spread) {
  if (spread == null) return '';
  if (spread == 0) return 'PK';
  final digits = spread == spread.roundToDouble()
      ? spread.abs().toInt().toString()
      : spread.abs().toString();
  return spread > 0 ? '+$digits' : '-$digits';
}

/// Score as `<Underdog> xx - <Favorite> yy`. A pick'em or missing
/// spread falls back to away-home order. Uses the same nicknames as the card.
String finalScoreLine(Game game) {
  final awayName = nicknameOf(game.away);
  final homeName = nicknameOf(game.home);
  final awayScore = game.awayScore!;
  final homeScore = game.homeScore!;
  final spread = game.spread;
  if (spread == null || spread == 0) {
    return '$awayName $awayScore - $homeName $homeScore';
  }
  // Positive away spread means the away team is the underdog.
  if (spread > 0) {
    return '$awayName $awayScore - $homeName $homeScore';
  }
  return '$homeName $homeScore - $awayName $awayScore';
}

String? cardStatus(Game game) {
  if (game.isFinal) {
    final score = finalScoreLine(game);
    if (game.note != null) return 'Final: $score · ${game.note}';
    return 'Final: $score';
  }
  if (game.note != null) return game.note;
  return null;
}

/// True if [pick] won, false if it lost, null if the game is not final,
/// or the pick is not in the game. A tie is a loss while [tieCountsAsLoss]
/// is on, otherwise null.
bool? pickWon(Game game, String? pick, {bool tieIsLoss = tieCountsAsLoss}) {
  if (pick == null || !game.isFinal) return null;
  if (pick != game.away && pick != game.home) return null;
  final teamScore = pick == game.home ? game.homeScore! : game.awayScore!;
  final oppScore = pick == game.home ? game.awayScore! : game.homeScore!;
  if (teamScore == oppScore) return tieIsLoss ? false : null;
  return teamScore > oppScore;
}

String weekMenuLabel(int week, Map<int, String> picks) {
  final marks = <String>[];
  if (week == currentWeek) marks.add('this week');
  if (weekPhase(week) == WeekPhase.past && !picks.containsKey(week)) {
    marks.add('needs a pick');
  }
  if (marks.isEmpty) return 'Week $week';
  return 'Week $week · ${marks.join(' · ')}';
}

DotTone dotTone({
  required int week,
  required int onScreen,
  required Map<int, String> picks,
}) {
  if (week == onScreen) return DotTone.accent;
  if (weekPhase(week) == WeekPhase.past && picks.containsKey(week)) {
    return DotTone.light;
  }
  return DotTone.dim;
}

enum DotTone { accent, light, dim }

/// Source note for a week's spreads, or empty when none is recorded.
String spreadSourceLine(int week) => spreadSources[week]?.label ?? '';
