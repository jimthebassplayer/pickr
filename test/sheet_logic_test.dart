import 'package:flutter_test/flutter_test.dart';
import 'package:pickr/data/game.dart';
import 'package:pickr/data/schedule.dart';
import 'package:pickr/data/season.dart';
import 'package:pickr/data/teams.dart';
import 'package:pickr/logic/sheet.dart';
import 'package:pickr/persistence/favorite_store.dart';
import 'package:pickr/persistence/pick_store.dart';

void main() {
  test('schedule covers the posted 2026 slate', () {
    expect(teamNicknames, hasLength(32));
    expect(currentWeek, 17);
    expect(seasonWeeks, 18);

    for (var week = 1; week <= 4; week++) {
      final games = gamesForWeek(week);
      expect(games, hasLength(16), reason: 'week $week');
      final teams = [
        for (final game in games) ...[game.away, game.home],
      ];
      expect(teams.toSet(), hasLength(32), reason: 'week $week');
      expect(games.every((game) => game.isFinal), isTrue, reason: 'week $week');
    }

    final week5 = gamesForWeek(5);
    expect(week5, hasLength(15));
    final week5Teams = [
      for (final game in week5) ...[game.away, game.home],
    ];
    expect(week5Teams.toSet(), hasLength(30));
    expect(week5.every((game) => game.isFinal), isTrue);

    final week6 = gamesForWeek(6);
    expect(week6, hasLength(14));
    expect(week6.every((game) => game.isFinal), isTrue);
    expect(week6.every((game) => game.spread != null), isTrue);

    final week7 = gamesForWeek(7);
    expect(week7, hasLength(14));
    expect(week7.every((game) => game.isFinal), isTrue);
    expect(week7.every((game) => game.spread != null), isTrue);

    final week8 = gamesForWeek(8);
    expect(week8, hasLength(14));
    expect(week8.every((game) => game.isFinal), isTrue);
    expect(week8.every((game) => game.spread == null), isTrue);

    final week9 = gamesForWeek(9);
    expect(week9, hasLength(15));
    expect(week9.every((game) => game.isFinal), isTrue);
    expect(week9.every((game) => game.spread != null), isTrue);

    final week10 = gamesForWeek(10);
    expect(week10, hasLength(14));
    expect(week10.every((game) => game.isFinal), isTrue);
    expect(week10.every((game) => game.spread != null), isTrue);

    final week11 = gamesForWeek(11);
    expect(week11, hasLength(13));
    expect(week11.every((game) => game.isFinal), isTrue);
    expect(week11.every((game) => game.spread != null), isTrue);

    final week12 = gamesForWeek(12);
    expect(week12, hasLength(16));
    expect(week12.every((game) => game.isFinal), isTrue);
    expect(week12.every((game) => game.spread != null), isTrue);
    expect(
      {
        for (final game in week12)
          (game.away, game.home, game.awayScore, game.homeScore),
      },
      {
        ('GB', 'LAR', 13, 26),
        ('CHI', 'DET', 39, 35),
        ('PHI', 'DAL', 39, 38),
        ('KC', 'BUF', 10, 13),
        ('DEN', 'PIT', 5, 27),
        ('NO', 'CIN', 9, 19),
        ('NYG', 'IND', 34, 30),
        ('NYJ', 'MIA', 23, 12),
        ('ATL', 'MIN', 14, 28),
        ('TEN', 'JAX', 20, 37),
        ('BAL', 'HOU', 23, 26),
        ('NE', 'LAC', 35, 10),
        ('WSH', 'ARI', 27, 17),
        ('SEA', 'SF', 17, 20),
        ('LV', 'CLE', 16, 13),
        ('CAR', 'TB', 38, 20),
      },
    );

    final week13 = gamesForWeek(13);
    expect(week13, hasLength(14));
    expect(week13.every((game) => game.isFinal), isTrue);
    expect(week13.every((game) => game.spread != null), isTrue);
    expect(
      {
        for (final game in week13)
          (game.away, game.home, game.awayScore, game.homeScore),
      },
      {
        ('KC', 'LAR', 17, 10),
        ('DET', 'ATL', 20, 12),
        ('JAX', 'CHI', 9, 27),
        ('CIN', 'CLE', 10, 27),
        ('WSH', 'TEN', 20, 27),
        ('GB', 'NO', 33, 20),
        ('SF', 'NYG', 33, 23),
        ('LAC', 'TB', 12, 20),
        ('MIA', 'DEN', 10, 41),
        ('PHI', 'ARI', 38, 39),
        ('CAR', 'MIN', 17, 30),
        ('BUF', 'NE', 24, 26),
        ('HOU', 'PIT', 10, 13),
        ('DAL', 'SEA', 10, 36),
      },
    );

    final week14 = gamesForWeek(14);
    expect(week14, hasLength(15));
    expect(week14.every((game) => game.isFinal), isTrue);
    expect(week14.every((game) => game.spread != null), isTrue);
    expect(
      {
        for (final game in week14)
          (game.away, game.home, game.awayScore, game.homeScore),
      },
      {
        ('MIN', 'NE', 10, 9),
        ('ATL', 'CLE', 13, 27),
        ('TEN', 'DET', 24, 31),
        ('CHI', 'MIA', 29, 23),
        ('DEN', 'NYJ', 24, 22),
        ('IND', 'PHI', 27, 0),
        ('HOU', 'WSH', 19, 22),
        ('NO', 'CAR', 35, 52),
        ('TB', 'BAL', 33, 32),
        ('LAC', 'LV', 41, 18),
        ('KC', 'CIN', 20, 30),
        ('LAR', 'SF', 12, 27),
        ('NYG', 'SEA', 10, 38),
        ('BUF', 'GB', 40, 37),
        ('PIT', 'JAX', 9, 27),
      },
    );

    final week15 = gamesForWeek(15);
    expect(week15, hasLength(16));
    expect(week15.every((game) => game.isFinal), isTrue);
    expect(week15.every((game) => game.spread != null), isTrue);
    expect(
      {
        for (final game in week15)
          (game.away, game.home, game.awayScore, game.homeScore),
      },
      {
        ('SF', 'LAC', 31, 21),
        ('SEA', 'PHI', 25, 17),
        ('CHI', 'BUF', 28, 34),
        ('MIA', 'GB', 7, 28),
        ('IND', 'TEN', 14, 20),
        ('CLE', 'NYG', 13, 21),
        ('BAL', 'PIT', 13, 13),
        ('NO', 'TB', 32, 20),
        ('ATL', 'WSH', 22, 21),
        ('CIN', 'CAR', 20, 45),
        ('JAX', 'HOU', 16, 10),
        ('NYJ', 'ARI', 35, 14),
        ('DEN', 'LV', 31, 30),
        ('DAL', 'LAR', 23, 30),
        ('DET', 'MIN', 27, 24),
        ('NE', 'KC', 23, 20),
      },
    );

    final week16 = gamesForWeek(16);
    expect(week16, hasLength(16));
    expect(week16.every((game) => game.isFinal), isTrue);
    expect(week16.every((game) => game.spread != null), isTrue);
    expect(
      {
        for (final game in week16)
          (game.away, game.home, game.awayScore, game.homeScore),
      },
      {
        ('HOU', 'PHI', 17, 13),
        ('GB', 'CHI', 19, 21),
        ('BUF', 'DEN', 24, 20),
        ('LAR', 'SEA', 13, 20),
        ('TB', 'ATL', 26, 9),
        ('CIN', 'IND', 41, 23),
        ('WSH', 'MIN', 17, 10),
        ('CAR', 'PIT', 16, 6),
        ('LAC', 'MIA', 22, 20),
        ('ARI', 'NO', 16, 41),
        ('NE', 'NYJ', 0, 34),
        ('CLE', 'BAL', 20, 23),
        ('TEN', 'LV', 10, 16),
        ('SF', 'KC', 9, 20),
        ('JAX', 'DAL', 30, 24),
        ('NYG', 'DET', 10, 17),
      },
    );

    final week17 = gamesForWeek(17);
    expect(week17, hasLength(16));
    expect(week17.every((game) => !game.isFinal), isTrue);
    expect(week17.every((game) => game.spread != null), isTrue);
    expect(
      {for (final game in week17) (game.away, game.home, game.spread)},
      {
        ('BAL', 'CIN', 8.5),
        ('DEN', 'NE', -2.5),
        ('KC', 'LAC', -6.5),
        ('LAR', 'TB', -3.5),
        ('WSH', 'JAX', 6.5),
        ('NO', 'ATL', -2.5),
        ('IND', 'CLE', 4.5),
        ('NYG', 'DAL', 2.5),
        ('PIT', 'TEN', -1.5),
        ('BUF', 'MIA', -16.5),
        ('MIN', 'NYJ', -4.5),
        ('SEA', 'CAR', -3.5),
        ('LV', 'ARI', -5.5),
        ('DET', 'CHI', 4.5),
        ('PHI', 'SF', 16.5),
        ('HOU', 'GB', 3.5),
      },
    );

    const futureCounts = {18: 16};
    for (final entry in futureCounts.entries) {
      final games = gamesForWeek(entry.key);
      expect(games, hasLength(entry.value), reason: 'week ${entry.key}');
      expect(games.every((game) => !game.isFinal), isTrue);
      final teams = [
        for (final game in games) ...[game.away, game.home],
      ];
      expect(
        teams.toSet(),
        hasLength(teams.length),
        reason: 'week ${entry.key}',
      );
      expect(
        games.every((game) => game.spread == null),
        isTrue,
        reason: 'week ${entry.key} spreads',
      );
    }
    final seaAtDenver = gamesForWeek(
      6,
    ).singleWhere((game) => game.away == 'SEA' && game.home == 'DEN');
    expect(formatSpread(seaAtDenver.spread), '-1.5');

    for (final game in schedule) {
      expect(teamNicknames.containsKey(game.away), isTrue, reason: game.away);
      expect(teamNicknames.containsKey(game.home), isTrue, reason: game.home);
      expect(game.away == game.home, isFalse);
      final scoresSet = game.awayScore != null && game.homeScore != null;
      final scoresBlank = game.awayScore == null && game.homeScore == null;
      expect(scoresSet || scoresBlank, isTrue);
    }

    expect(
      schedule
          .where((game) => game.note != null)
          .map((game) => '${game.week} ${game.note}'),
      [
        '1 Melbourne',
        '3 Brazil',
        '4 London',
        '5 London',
        '6 London',
        '7 France',
        '9 Spain',
        '10 Germany',
      ],
    );
  });

  test('records entering week 5 include week 4 and the away spread', () {
    final seahawks = snapshotEnteringWeek('SEA', 5);
    expect(seahawks.record, '(3-1)');
    expect(seahawks.recent.map((line) => line.label), [
      'W 30-23 at home',
      'L 31-33 at Commanders',
    ]);

    final niners = snapshotEnteringWeek('SF', 5);
    expect(niners.record, '(4-0)');
    expect(niners.recent.map((line) => line.label), [
      'W 24-14 at home',
      'W 36-30 at home',
    ]);

    final slate = gamesForWeek(
      5,
    ).singleWhere((game) => game.away == 'SF' && game.home == 'SEA');
    expect(formatSpread(slate.spread), '+3');
    expect(snapshotEnteringWeek('SF', 6).record, '(5-0)');
    expect(
      snapshotEnteringWeek('SEA', 6).recent.first.label,
      'L 29-32 at home',
    );
    expect(snapshotEnteringWeek('SEA', 1).record, '(0-0)');
    expect(snapshotEnteringWeek('SEA', 1).recent, isEmpty);
  });

  test('spread formatting', () {
    expect(formatSpread(null), isEmpty);
    expect(formatSpread(0), 'PK');
    expect(formatSpread(-7), '-7');
    expect(formatSpread(3), '+3');
    expect(formatSpread(-6.5), '-6.5');
    expect(formatSpread(3.5), '+3.5');
  });

  test('card status keeps the site note', () {
    final melbourne = schedule.firstWhere((game) => game.note == 'Melbourne');
    expect(cardStatus(melbourne), 'Final: 49ers 27 - Rams 7 · Melbourne');
    final london = schedule.firstWhere(
      (game) => game.week == 6 && game.note == 'London',
    );
    expect(cardStatus(london), 'Final: Texans 34 - Jaguars 31 · London');
    final france = schedule.firstWhere((game) => game.note == 'France');
    expect(cardStatus(france), 'Final: Saints 10 - Steelers 16 · France');
    final londonFinal = schedule.firstWhere(
      (game) => game.week == 5 && game.note == 'London',
    );
    expect(cardStatus(londonFinal), 'Final: Eagles 17 - Jaguars 19 · London');
    final plain = schedule.firstWhere(
      (game) => game.week == 1 && game.away == 'NE',
    );
    expect(cardStatus(plain), 'Final: Patriots 10 - Seahawks 13');
  });

  test('final score lists the underdog first', () {
    // Positive away spread: away is the underdog, even if they won.
    expect(
      cardStatus(
        const Game(
          week: 12,
          away: 'PHI',
          home: 'DAL',
          spread: 8.5,
          awayScore: 39,
          homeScore: 38,
        ),
      ),
      'Final: Eagles 39 - Cowboys 38',
    );
    // Negative away spread: home is the underdog.
    expect(
      cardStatus(
        const Game(
          week: 12,
          away: 'CHI',
          home: 'DET',
          spread: -2.5,
          awayScore: 39,
          homeScore: 35,
        ),
      ),
      'Final: Lions 35 - Bears 39',
    );
    expect(
      cardStatus(
        const Game(
          week: 1,
          away: 'GB',
          home: 'MIN',
          spread: 0,
          awayScore: 17,
          homeScore: 20,
        ),
      ),
      'Final: Packers 17 - Vikings 20',
    );
    expect(
      cardStatus(
        const Game(
          week: 8,
          away: 'CLE',
          home: 'PIT',
          awayScore: 6,
          homeScore: 27,
        ),
      ),
      'Final: Browns 6 - Steelers 27',
    );
    expect(
      cardStatus(const Game(week: 12, away: 'DEN', home: 'PIT', spread: -2.5)),
      isNull,
    );
  });

  test(
    'a used team stays visible, and so does a game with both teams used',
    () {
      final picks = {1: 'SEA'};
      final week2 = visibleGames(2, picks);
      expect(
        week2.any((game) => game.away == 'SEA' && game.home == 'ARI'),
        isTrue,
      );
      final seaAtArizona = week2.singleWhere(
        (game) => game.away == 'SEA' && game.home == 'ARI',
      );
      expect(teamIsUsed('SEA', 2, picks), isTrue);
      expect(teamIsUsed('ARI', 2, picks), isFalse);
      expect(canPickTeam(seaAtArizona, 'SEA', picks), isFalse);
      expect(canPickTeam(seaAtArizona, 'ARI', picks), isTrue);

      expect(visibleGames(1, {1: 'SEA'}), hasLength(16));
      expect(showUsedFooter(1, {1: 'SEA'}), isFalse);
      expect(showUsedFooter(2, picks), isTrue);

      final both = {1: 'ATL', 2: 'GB'};
      expect(
        visibleGames(
          3,
          both,
        ).any((game) => game.away == 'ATL' && game.home == 'GB'),
        isTrue,
      );
      expect(visibleGames(3, both), hasLength(gamesForWeek(3).length));
      final bothUsed = visibleGames(
        3,
        both,
      ).singleWhere((game) => game.away == 'ATL' && game.home == 'GB');
      expect(canPickTeam(bothUsed, 'ATL', both), isFalse);
      expect(canPickTeam(bothUsed, 'GB', both), isFalse);
      expect(cardIsDimmed(bothUsed, both), isTrue);
      final oneUsed = visibleGames(
        3,
        both,
      ).firstWhere((game) => game.away != 'ATL' && game.home != 'GB');
      expect(cardIsDimmed(oneUsed, both), isFalse);
    },
  );

  test('both-used games sink to the bottom, largest line first', () {
    const openFavorite = Game(week: 9, away: 'BUF', home: 'MIN', spread: -10);
    const openUnderdog = Game(week: 9, away: 'NO', home: 'CIN', spread: 9.5);
    const openNoLine = Game(week: 9, away: 'CLE', home: 'PIT');
    const bothSmall = Game(week: 9, away: 'ATL', home: 'GB', spread: 2.5);
    const bothBig = Game(week: 9, away: 'DAL', home: 'NYG', spread: -7.5);
    const bothMid = Game(week: 9, away: 'SEA', home: 'ARI', spread: 4.5);
    const bothNoLine = Game(week: 9, away: 'TEN', home: 'JAX');
    final used = {'CIN', 'ATL', 'GB', 'DAL', 'NYG', 'SEA', 'ARI', 'TEN', 'JAX'};

    expect(
      orderedGames([
        bothSmall,
        openNoLine,
        bothNoLine,
        openUnderdog,
        bothBig,
        openFavorite,
        bothMid,
      ], used: used).map((game) => '${game.away}@${game.home}'),
      [
        'BUF@MIN', // group A
        'NO@CIN', // group B
        'CLE@PIT', // no line
        'DAL@NYG', // both used, 7.5
        'SEA@ARI', // both used, 4.5
        'ATL@GB', // both used, 2.5
        'TEN@JAX', // both used, no line
      ],
    );

    // A starred both-used game still stays at the bottom.
    expect(
      orderedGames(
        [bothBig, openFavorite, openUnderdog],
        used: used,
        favorites: {'DAL'},
      ).map((game) => game.away),
      ['BUF', 'NO', 'DAL'],
    );
  });

  test('changing a pick drops a later pick of that team only', () {
    final replaced = picksAfterSelecting(
      picks: {1: 'SEA', 2: 'ARI', 3: 'GB'},
      week: 1,
      team: 'ARI',
    );
    expect(replaced, {1: 'ARI', 3: 'GB'});

    final opponentStays = picksAfterSelecting(
      picks: {1: 'NE', 2: 'ARI'},
      week: 1,
      team: 'SEA',
    );
    expect(opponentStays, {1: 'SEA', 2: 'ARI'});

    expect(picksAfterClearingWeek({1: 'SEA', 2: 'ARI', 3: 'GB'}, 1), {
      2: 'ARI',
      3: 'GB',
    });
    expect(picksAfterClearingWeek({1: 'SEA'}, 1), isEmpty);
  });

  test('week copy, locks, and navigation', () {
    const throughEight = {
      1: 'NE',
      2: 'GB',
      3: 'KC',
      4: 'DAL',
      5: 'SEA',
      6: 'IND',
      7: 'HOU',
      8: 'CAR',
    };
    const throughNine = {...throughEight, 9: 'BUF'};
    const throughTen = {...throughNine, 10: 'KC'};
    const throughEleven = {...throughTen, 11: 'BUF'};
    const throughTwelve = {...throughEleven, 12: 'KC'};
    const throughThirteen = {...throughTwelve, 13: 'KC'};
    const throughFourteen = {...throughThirteen, 14: 'MIN'};
    const throughFifteen = {...throughFourteen, 15: 'SF'};
    const throughSixteen = {...throughFifteen, 16: 'HOU'};
    const throughSeventeen = {...throughSixteen, 17: 'BAL'};
    expect(weekInstruction(1, {}), 'Enter the team you picked for Week 1');
    expect(weekInstruction(1, {1: 'SEA'}), isEmpty);
    expect(weekInstruction(2, {}), "You haven't picked for Week 1 yet.");
    expect(
      weekInstruction(2, {1: 'SEA'}),
      'Enter the team you picked for Week 2',
    );
    expect(weekInstruction(2, {1: 'SEA', 2: 'ARI'}), isEmpty);
    expect(
      weekInstruction(17, {}),
      'Week 17 stays closed until Weeks 1–16 are filled in.',
    );
    expect(weekInstruction(17, throughSixteen), isEmpty);
    expect(weekAcceptsPicks(1, {}), isTrue);
    expect(weekAcceptsPicks(2, {}), isFalse);
    expect(weekAcceptsPicks(2, {1: 'SEA'}), isTrue);
    expect(weekAcceptsPicks(4, {1: 'NE', 3: 'KC'}), isFalse);
    expect(weekAcceptsPicks(5, {}), isFalse);
    expect(weekAcceptsPicks(5, {1: 'NE', 2: 'GB', 3: 'KC', 4: 'DAL'}), isTrue);
    expect(weekAcceptsPicks(6, {1: 'NE', 2: 'GB', 3: 'KC', 4: 'DAL'}), isFalse);
    expect(
      weekAcceptsPicks(6, {1: 'NE', 2: 'GB', 3: 'KC', 4: 'DAL', 5: 'SEA'}),
      isTrue,
    );
    expect(weekAcceptsPicks(17, throughSixteen), isTrue);
    expect(weekAcceptsPicks(18, throughSixteen), isFalse);
    expect(weekAcceptsPicks(18, throughSeventeen), isFalse);

    expect(
      futureWeekInstruction(6, posted: false),
      "Matchups and spreads for Week 6 aren't posted yet. "
      "You can look ahead, but there's nothing to pick.",
    );
    expect(
      futureWeekInstruction(6, posted: true),
      'Week 6 — look only, not open for picks.',
    );
    expect(
      weekInstruction(18, {}),
      "You haven't picked for Week 1, Week 2, Week 3, Week 4, Week 5, Week 6, "
      'Week 7, Week 8, Week 9, Week 10, Week 11, Week 12, Week 13, Week 14, Week 15, Week 16, Week 17 yet.',
    );
    expect(
      weekInstruction(18, throughSeventeen),
      'Week 18 — look only, not open for picks.',
    );

    expect(selectBlockedMessage(1, {}), isNull);
    expect(selectBlockedMessage(2, {}), "You haven't picked for Week 1 yet.");
    expect(
      selectBlockedMessage(6, {}),
      "You haven't picked for Week 1, Week 2, Week 3, Week 4, Week 5 yet.",
    );
    expect(
      selectBlockedMessage(5, {1: 'NE', 3: 'KC'}),
      "You haven't picked for Week 2, Week 4 yet.",
    );
    expect(
      selectBlockedMessage(6, {1: 'NE', 3: 'KC', 4: 'DAL'}),
      "You haven't picked for Week 2, Week 5 yet.",
    );
    final caughtUpPicks = {1: 'NE', 2: 'GB', 3: 'KC', 4: 'DAL'};
    final throughFive = {...caughtUpPicks, 5: 'SEA'};
    expect(
      selectBlockedMessage(18, throughFive),
      "You haven't picked for Week 6, Week 7, Week 8, Week 9, Week 10, "
      'Week 11, Week 12, Week 13, Week 14, Week 15, Week 16, Week 17 yet.',
    );
    expect(selectBlockedMessage(6, throughFive), isNull);
    expect(selectBlockedMessage(17, throughSixteen), isNull);
    expect(
      selectBlockedMessage(18, throughSeventeen),
      'Week 18 — look only, not open for picks.',
    );
    expect(selectBlockedMessage(5, caughtUpPicks), isNull);

    expect(
      stillOpenLine({}),
      'Still open: Week 1, Week 2, Week 3, Week 4, Week 5, Week 6, Week 7, '
      'Week 8, Week 9, Week 10, Week 11, Week 12, Week 13, Week 14, Week 15, Week 16',
    );
    expect(
      stillOpenLine({1: 'NE', 3: 'KC'}),
      'Still open: Week 2, Week 4, Week 5, Week 6, Week 7, Week 8, Week 9, '
      'Week 10, Week 11, Week 12, Week 13, Week 14, Week 15, Week 16',
    );
    expect(stillOpenLine(throughSixteen), isEmpty);

    expect(weekMenuLabel(17, {}), 'Week 17 · this week');
    expect(weekMenuLabel(2, {}), 'Week 2 · needs a pick');
    expect(weekMenuLabel(2, {2: 'GB'}), 'Week 2');
    expect(weekMenuLabel(18, {}), 'Week 18');

    final openFinal = Game(
      week: 17,
      away: 'BUF',
      home: 'MIN',
      spread: -3,
      awayScore: 10,
      homeScore: 20,
    );
    const caughtUp = throughSixteen;
    expect(gameAcceptsPicks(openFinal, caughtUp), isFalse);
    expect(cardIsDimmed(openFinal, caughtUp), isTrue);
    final week17Open = gamesForWeek(17).first;
    expect(cardIsDimmed(week17Open, {}), isTrue);
    expect(cardIsDimmed(week17Open, caughtUp), isFalse);
    expect(gameAcceptsPicks(week17Open, caughtUp), isTrue);
    expect(cardIsDimmed(gamesForWeek(2).first, {}), isFalse);
    expect(cardIsDimmed(gamesForWeek(18).first, {}), isFalse);
    expect(cardIsDimmed(gamesForWeek(18).first, caughtUp), isFalse);
    expect(
      gameAcceptsPicks(
        const Game(week: 17, away: 'MIA', home: 'BUF', spread: 16.5),
        caughtUp,
      ),
      isTrue,
    );
    // Records entering weeks 12 and 13 for teams in the week 12 openers.
    expect(snapshotEnteringWeek('CHI', 12).record, '(8-2)');
    expect(snapshotEnteringWeek('DET', 12).record, '(8-2)');
    expect(snapshotEnteringWeek('KC', 12).record, '(8-2)');
    expect(snapshotEnteringWeek('BUF', 12).record, '(9-1)');
    expect(snapshotEnteringWeek('CHI', 13).record, '(9-2)');
    expect(snapshotEnteringWeek('DET', 13).record, '(8-3)');
    expect(snapshotEnteringWeek('KC', 13).record, '(8-3)');
    expect(snapshotEnteringWeek('BUF', 13).record, '(10-1)');

    final week1 = gamesForWeek(1).first;
    expect(gameAcceptsPicks(week1, {}), isTrue);
    expect(pickWon(week1, 'SEA'), isTrue);
    expect(pickWon(week1, 'NE'), isFalse);
    expect(pickWon(week1, null), isNull);

    expect(dotTone(week: 3, onScreen: 3, picks: {}), DotTone.accent);
    expect(dotTone(week: 1, onScreen: 3, picks: {1: 'SEA'}), DotTone.light);
    expect(dotTone(week: 2, onScreen: 3, picks: {1: 'SEA'}), DotTone.dim);
    expect(dotTone(week: 5, onScreen: 1, picks: {}), DotTone.dim);
  });

  test('matchups sort unused favorites ahead of unused underdogs', () {
    const bigFavorite = Game(week: 17, away: 'TEN', home: 'JAX', spread: 14.5);
    const midFavorite = Game(week: 17, away: 'WSH', home: 'ARI', spread: -7.5);
    const smallFavorite = Game(week: 17, away: 'NE', home: 'LAC', spread: 1.5);

    // Unused favorites: largest line first, then smaller.
    expect(
      orderedGames([
        smallFavorite,
        bigFavorite,
        midFavorite,
      ], used: {}).map((game) => game.away),
      ['TEN', 'WSH', 'NE'],
    );

    const usedBigFavorite = Game(
      week: 17,
      away: 'NO',
      home: 'CIN',
      spread: 9.5,
    );
    const usedMidFavorite = Game(
      week: 17,
      away: 'PHI',
      home: 'DAL',
      spread: 8.5,
    );
    const usedSmallFavorite = Game(
      week: 17,
      away: 'ATL',
      home: 'MIN',
      spread: 6.5,
    );

    // Favorite-used games sit below every unused-favorite game, and
    // unused underdogs sort by the smallest line first.
    expect(
      orderedGames(
        [
          usedBigFavorite,
          smallFavorite,
          usedSmallFavorite,
          midFavorite,
          usedMidFavorite,
        ],
        used: {'CIN', 'DAL', 'MIN'},
      ).map((game) => game.away),
      ['WSH', 'NE', 'ATL', 'PHI', 'NO'],
    );

    const pickEmHomeUnused = Game(week: 17, away: 'GB', home: 'DET', spread: 0);
    const pickEmHomeUsed = Game(week: 17, away: 'DAL', home: 'NYG', spread: 0);

    expect(favoredTeam(pickEmHomeUnused), 'DET');
    expect(underdogTeam(pickEmHomeUnused), 'GB');

    // Home unused: pick'em is group A at 0, so it sits under every
    // unused favorite with a real line.
    expect(
      orderedGames(
        [pickEmHomeUnused, usedSmallFavorite, smallFavorite],
        used: {'MIN'},
      ).map((game) => game.away),
      ['NE', 'GB', 'ATL'],
    );

    // Home used, away unused: pick'em is group B at 0, so it sits at
    // the top of the unused-underdog block.
    expect(
      orderedGames(
        [usedSmallFavorite, smallFavorite, pickEmHomeUsed],
        used: {'MIN', 'NYG'},
      ).map((game) => game.away),
      ['NE', 'DAL', 'ATL'],
    );

    const noLineEarly = Game(week: 8, away: 'CLE', home: 'NO');
    const noLineLate = Game(week: 8, away: 'NYJ', home: 'KC');

    // Games with no line follow group B, away nickname then original order.
    expect(
      orderedGames(
        [noLineLate, usedBigFavorite, noLineEarly, smallFavorite],
        used: {'CIN'},
      ).map((game) => game.away),
      ['NE', 'NO', 'CLE', 'NYJ'],
    );

    final earlierKickoff = Game(
      week: 17,
      away: 'SEA',
      home: 'SF',
      spread: 3.5,
      kickoff: DateTime.utc(2026, 11, 29, 18, 0),
    );
    final laterKickoff = Game(
      week: 17,
      away: 'NYJ',
      home: 'MIA',
      spread: 3.5,
      kickoff: DateTime.utc(2026, 11, 29, 21, 25),
    );
    expect(
      orderedGames([
        laterKickoff,
        earlierKickoff,
      ], used: {}).map((game) => game.away),
      ['SEA', 'NYJ'],
    );

    // Same kickoff and spread: away nickname, then original (stable) order.
    final first = Game(
      week: 17,
      away: 'CHI',
      home: 'DET',
      spread: -2.5,
      kickoff: DateTime.utc(2026, 11, 26, 18, 0),
    );
    final second = Game(
      week: 17,
      away: 'CHI',
      home: 'GB',
      spread: -2.5,
      kickoff: DateTime.utc(2026, 11, 26, 18, 0),
    );
    // Away names match, so the original order is kept.
    expect(orderedGames([second, first], used: {}).map((game) => game.home), [
      'GB',
      'DET',
    ]);
    expect(orderedGames([first, second], used: {}).map((game) => game.home), [
      'DET',
      'GB',
    ]);

    final sameIdentityFirst = Game(
      week: 17,
      away: 'KC',
      home: 'BUF',
      spread: 2.5,
    );
    final sameIdentitySecond = Game(
      week: 17,
      away: 'KC',
      home: 'BUF',
      spread: 2.5,
    );
    expect(orderedGames([sameIdentityFirst, sameIdentitySecond], used: {}), [
      sameIdentityFirst,
      sameIdentitySecond,
    ]);
    expect(orderedGames([sameIdentitySecond, sameIdentityFirst], used: {}), [
      sameIdentitySecond,
      sameIdentityFirst,
    ]);

    // Current-week finals sink below still-open games, but keep A/B
    // order inside that bottom block. Other weeks stay put.
    const openFavorite = Game(week: 17, away: 'NE', home: 'LAC', spread: 1.5);
    const openUnderdog = Game(week: 17, away: 'ATL', home: 'MIN', spread: 6.5);
    const openNoLine = Game(week: 17, away: 'CLE', home: 'NO');
    const finishedBigFavorite = Game(
      week: 17,
      away: 'TEN',
      home: 'JAX',
      spread: 14.5,
      awayScore: 10,
      homeScore: 20,
    );
    const finishedSmallFavorite = Game(
      week: 17,
      away: 'WSH',
      home: 'ARI',
      spread: -7.5,
      awayScore: 17,
      homeScore: 20,
    );
    const finishedUnderdog = Game(
      week: 17,
      away: 'NO',
      home: 'CIN',
      spread: 9.5,
      awayScore: 14,
      homeScore: 21,
    );
    const pastFinishedFavorite = Game(
      week: 11,
      away: 'BUF',
      home: 'TB',
      spread: 16.5,
      awayScore: 7,
      homeScore: 30,
    );
    expect(
      orderedGames(
        [
          finishedUnderdog,
          openUnderdog,
          finishedBigFavorite,
          openNoLine,
          finishedSmallFavorite,
          openFavorite,
          pastFinishedFavorite,
        ],
        used: {'MIN', 'CIN'},
      ).map((game) => '${game.away}@${game.home}'),
      [
        'BUF@TB', // past week, stays in group A
        'NE@LAC', // open group A
        'ATL@MIN', // open group B
        'CLE@NO', // open, no line
        'TEN@JAX', // sunk group A, larger line first
        'WSH@ARI', // sunk group A
        'NO@CIN', // sunk group B
      ],
    );

    final week1 = orderedGames(gamesForWeek(1), used: {});
    expect(week1.first.away, 'ARI');
    expect(week1.first.home, 'LAC');
    expect(week1[1].away, 'CLE');

    final week7 = orderedGames(gamesForWeek(7), used: {});
    expect(week7.first.away, 'NYG');
  });

  test('current pick and starred matchups float to the top', () {
    const bigFavorite = Game(week: 9, away: 'BUF', home: 'MIN', spread: -10);
    const midFavorite = Game(week: 9, away: 'ARI', home: 'SEA', spread: 10);
    const smallFavorite = Game(week: 9, away: 'DAL', home: 'IND', spread: 3);
    const noLineEarly = Game(week: 9, away: 'CLE', home: 'NO');
    const noLineLate = Game(week: 9, away: 'NYJ', home: 'KC');
    final games = [
      smallFavorite,
      bigFavorite,
      midFavorite,
      noLineEarly,
      noLineLate,
    ];

    // No float: same A / no-line order as before.
    expect(orderedGames(games, used: {}).map((game) => game.away), [
      'BUF',
      'ARI',
      'DAL',
      'CLE',
      'NYJ',
    ]);

    // Starred matchups float above the rest. Current pick floats above stars.
    expect(
      orderedGames(
        games,
        used: {},
        favorites: {'NYJ'},
      ).map((game) => game.away),
      ['NYJ', 'BUF', 'ARI', 'DAL', 'CLE'],
    );
    expect(
      orderedGames(
        games,
        used: {},
        pick: 'DAL',
        favorites: {'NYJ'},
      ).map((game) => game.away),
      ['DAL', 'NYJ', 'BUF', 'ARI', 'CLE'],
    );
    expect(
      orderedGames(gamesForWeek(7), used: {}, favorites: {'DEN'}).first.away,
      'DEN',
    );

    // Within the starred block, unused favorites still sort ahead of
    // unused underdogs, and current-week finals sink only inside the block.
    const starredOpenFavorite = Game(
      week: 17,
      away: 'WSH',
      home: 'ARI',
      spread: -7.5,
    );
    const starredUsedFavorite = Game(
      week: 17,
      away: 'NO',
      home: 'CIN',
      spread: 9.5,
    );
    const starredFinished = Game(
      week: 17,
      away: 'CHI',
      home: 'DET',
      spread: -2.5,
      awayScore: 39,
      homeScore: 35,
    );
    const openFavorite = Game(week: 17, away: 'NE', home: 'LAC', spread: 1.5);
    const finishedUnstarred = Game(
      week: 17,
      away: 'PHI',
      home: 'DAL',
      spread: 8.5,
      awayScore: 39,
      homeScore: 38,
    );
    expect(
      orderedGames(
        [
          finishedUnstarred,
          openFavorite,
          starredFinished,
          starredUsedFavorite,
          starredOpenFavorite,
        ],
        used: {'CIN'},
        favorites: {'WSH', 'NO', 'CHI'},
      ).map((game) => game.away),
      [
        'WSH', // starred, open group A
        'NO', // starred, open group B
        'CHI', // starred current-week final, still in the float block
        'NE', // not starred, open group A
        'PHI', // not starred, current-week final sinks
      ],
    );

    // A current-week final still floats when it is this week's pick.
    expect(
      orderedGames(
        [openFavorite, starredFinished],
        used: {},
        pick: 'CHI',
      ).map((game) => game.away),
      ['CHI', 'NE'],
    );
  });

  test('favorites round-trip through storage encoding', () {
    expect(encodeFavorites({'SEA', 'GB'}), '["GB","SEA"]');
    expect(decodeFavorites('["SEA","NOPE"]'), {'SEA'});
    expect(decodeFavorites(null), isEmpty);
    expect(decodeFavorites('nope'), isEmpty);
  });

  test('picks round-trip through storage encoding', () {
    final encoded = encodePicks({1: 'SEA', 4: 'DAL'});
    expect(decodePicks(encoded), {1: 'SEA', 4: 'DAL'});
    expect(decodePicks(null), isEmpty);
    expect(decodePicks('not json'), isEmpty);
    expect(decodePicks('{"1":"NOPE","9":"SEA","0":"GB"}'), {9: 'SEA'});
  });
  test('a tie is a survivor loss and shows in the record', () {
    final tie = gamesForWeek(
      5,
    ).singleWhere((game) => game.away == 'NYG' && game.home == 'WSH');
    expect(tieCountsAsLoss, isTrue);
    expect(pickWon(tie, 'NYG'), isFalse);
    expect(pickWon(tie, 'WSH'), isFalse);
    expect(pickWon(tie, 'NYG', tieIsLoss: false), isNull);

    final giants = snapshotEnteringWeek('NYG', 6);
    expect(giants.record, '(3-1-1)');
    expect(giants.recent.first.label, 'T 27-27 at Commanders');
    expect(snapshotEnteringWeek('NYG', 7).record, '(3-2-1)');
    expect(snapshotEnteringWeek('WSH', 6).record, '(1-3-1)');
    expect(snapshotEnteringWeek('SEA', 6).record, '(3-2)');
  });

  test('spread source note follows the week data', () {
    expect(
      spreadSourceLine(7),
      'Spreads from eDraft (avg of sportsbooks), updated Oct 20, 3:48 PM ET',
    );
    expect(
      spreadSourceLine(9),
      'Spreads from eDraft / FOX bet365 / CBS DraftKings consensus, '
      'updated Nov 8, 11:18 AM ET',
    );
    expect(
      spreadSourceLine(10),
      'Spreads from Covers.com (majority line across sportsbooks), '
      'updated Nov 10, 10:16 AM ET',
    );
    expect(
      spreadSourceLine(11),
      'Spreads from Covers.com (majority line across sportsbooks), '
      'updated Nov 17, 10:21 AM ET',
    );
    expect(
      spreadSourceLine(12),
      'Spreads from Covers.com (majority line across sportsbooks), '
      'updated Nov 24, 10:25 AM ET',
    );
    expect(
      spreadSourceLine(13),
      'Spreads from Covers.com (majority line across sportsbooks), '
      'updated Dec 1, 10:18 AM ET',
    );
    expect(
      spreadSourceLine(14),
      'Spreads from Covers.com (majority line across sportsbooks), '
      'updated Dec 8, 1:15 PM ET',
    );
    expect(
      spreadSourceLine(15),
      'Spreads from Covers.com (majority line across sportsbooks), '
      'updated Dec 15, 10:19 AM ET',
    );
    expect(
      spreadSourceLine(16),
      'Spreads from Covers.com (majority line across sportsbooks), '
      'updated Dec 22, 10:25 AM ET',
    );
    expect(
      spreadSourceLine(17),
      'Spreads from Covers.com (majority line across sportsbooks), '
      'updated Dec 29, 10:28 AM ET',
    );
    expect(spreadSourceLine(6), isEmpty);
    expect(spreadSourceLine(8), isEmpty);
  });
}
