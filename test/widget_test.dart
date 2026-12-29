import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pickr/main.dart';
import 'package:pickr/persistence/favorite_store.dart';
import 'package:pickr/persistence/pick_store.dart';
import 'package:pickr/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> openSheet(
    WidgetTester tester, {
    PickStore? store,
    FavoriteStore? favorites,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      PickrApp(
        store: store ?? MemoryPickStore(),
        favorites: favorites ?? MemoryFavoriteStore(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> dismissSnackBar(WidgetTester tester) async {
    final scaffold = find.byType(Scaffold);
    if (scaffold.evaluate().isEmpty) return;
    ScaffoldMessenger.of(tester.element(scaffold.first)).hideCurrentSnackBar();
    await tester.pumpAndSettle();
  }

  Future<void> scrollListToTop(WidgetTester tester) async {
    final list = find.byKey(const Key('matchup-list'));
    if (list.evaluate().isEmpty) return;
    for (var i = 0; i < 8; i++) {
      await tester.drag(list, const Offset(0, 800));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> revealKey(WidgetTester tester, Key key) async {
    await scrollListToTop(tester);
    final finder = find.byKey(key);
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(finder, 400);
    }
    await tester.pumpAndSettle();
  }

  Future<void> tapTeam(WidgetTester tester, String code) async {
    await dismissSnackBar(tester);
    final finder = find.byKey(Key('team-$code'));
    await revealKey(tester, Key('team-$code'));
    final rect = tester.getRect(finder);
    await tester.tapAt(Offset(rect.left + 16, rect.center.dy));
    await tester.pumpAndSettle();
  }

  Future<void> jumpTo(WidgetTester tester, int week) async {
    await tester.tap(find.byKey(const Key('week-menu')));
    await tester.pumpAndSettle();
    final item = find.byKey(Key('jump-$week'));
    await tester.ensureVisible(item);
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  bool teamIsSelected(WidgetTester tester, String code) {
    final materials = tester.widgetList<Material>(
      find.ancestor(
        of: find.byKey(Key('team-$code')),
        matching: find.byType(Material),
      ),
    );
    return materials.any((material) => material.color == AppColors.accent);
  }

  Future<void> swipe(
    WidgetTester tester,
    Offset delta, {
    required Finder from,
  }) async {
    final gesture = await tester.startGesture(tester.getCenter(from));
    await gesture.moveBy(delta);
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('fresh install opens on week 1 and keeps week 17 closed', (
    tester,
  ) async {
    await openSheet(tester);

    expect(find.text('Clear'), findsNothing);
    expect(find.byKey(const Key('sheet')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 1',
    );
    expect(find.byKey(const Key('dot-1')), findsOneWidget);
    expect(find.byKey(const Key('dot-18')), findsOneWidget);
    expect(find.text('Enter the team you picked for Week 1'), findsOneWidget);
    expect(
      find.text(
        'Still open: Week 1, Week 2, Week 3, Week 4, Week 5, Week 6, Week 7, '
        'Week 8, Week 9, Week 10, Week 11, Week 12, Week 13, Week 14, Week 15, Week 16',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('next-week')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 2',
    );
    expect(find.text("You haven't picked for Week 1 yet."), findsOneWidget);

    await tapTeam(tester, 'ARI');
    expect(teamIsSelected(tester, 'ARI'), isFalse);
    expect(find.text("You haven't picked for Week 1 yet."), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('prev-week')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 1',
    );

    await swipe(
      tester,
      const Offset(-220, 0),
      from: find.byKey(const Key('week-instruction')),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 2',
    );

    await jumpTo(tester, 17);
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 17',
    );
    expect(
      find.text('Week 17 stays closed until Weeks 1–16 are filled in.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Still open: Week 1, Week 2, Week 3, Week 4, Week 5, Week 6, Week 7, '
        'Week 8, Week 9, Week 10, Week 11, Week 12, Week 13, Week 14, Week 15, Week 16',
      ),
      findsOneWidget,
    );

    await tapTeam(tester, 'BUF');
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byIcon(Icons.close), findsNothing);
    expect(teamIsSelected(tester, 'BUF'), isFalse);
    expect(
      find.text(
        "You haven't picked for Week 1, Week 2, Week 3, Week 4, Week 5, "
        'Week 6, Week 7, Week 8, Week 9, Week 10, Week 11, Week 12, Week 13, Week 14, Week 15, Week 16 yet.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the week menu jumps ahead without a pick', (tester) async {
    await openSheet(tester);
    await jumpTo(tester, 18);
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 18',
    );
    expect(find.byKey(const Key('matchup-list')), findsOneWidget);
    final missing = [
      for (var week = 1; week < 18; week++) 'Week $week',
    ].join(', ');
    expect(find.text("You haven't picked for $missing yet."), findsOneWidget);

    await tapTeam(tester, 'SEA');
    expect(teamIsSelected(tester, 'SEA'), isFalse);
    expect(find.text("You haven't picked for $missing yet."), findsNWidgets(2));
  });

  testWidgets('a loss still lets the next week open, and a win shows a check', (
    tester,
  ) async {
    await openSheet(tester);

    await tapTeam(tester, 'NE');
    expect(find.text('Enter the team you picked for Week 1'), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const Key('team-NE')), 400);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('team-NE')),
        matching: find.byIcon(Icons.close),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('next-week')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 2',
    );

    await jumpTo(tester, 1);
    await tapTeam(tester, 'SEA');
    await tester.scrollUntilVisible(find.byKey(const Key('team-SEA')), 400);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('team-SEA')),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.close), findsNothing);

    await swipe(
      tester,
      const Offset(-220, 0),
      from: find.byKey(const Key('still-open')),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 2',
    );
  });

  testWidgets('swipe on a team button does not change the week', (
    tester,
  ) async {
    await openSheet(tester);
    await tapTeam(tester, 'SEA');
    await tester.scrollUntilVisible(find.byKey(const Key('team-SEA')), 400);
    await tester.pumpAndSettle();

    await swipe(
      tester,
      const Offset(-220, 0),
      from: find.byKey(const Key('team-SEA')),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 1',
    );

    await swipe(
      tester,
      const Offset(-220, 0),
      from: find.byKey(const Key('week-menu')),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 1',
    );
  });

  testWidgets('a used team stays on the card and cannot be tapped', (
    tester,
  ) async {
    await openSheet(tester, store: MemoryPickStore({1: 'SEA'}));
    await jumpTo(tester, 2);

    final card = find.byKey(const Key('game-SEA-ARI'));
    await tester.scrollUntilVisible(card, 400);
    await tester.pumpAndSettle();

    expect(card, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('team-SEA')),
        matching: find.text('USED'),
      ),
      findsOneWidget,
    );
    expect(find.text(usedFooter), findsOneWidget);

    await tapTeam(tester, 'SEA');
    expect(find.byIcon(Icons.check), findsNothing);
    expect(find.byIcon(Icons.close), findsNothing);

    await tapTeam(tester, 'ARI');
    await tester.scrollUntilVisible(find.byKey(const Key('team-ARI')), 400);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('team-ARI')),
        matching: find.byIcon(Icons.close),
      ),
      findsOneWidget,
    );
  });

  double cardOpacity(WidgetTester tester, Key key) {
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: find.byKey(key), matching: find.byType(Opacity)).first,
    );
    return opacity.opacity;
  }

  testWidgets('a both-used game is listed grayed out at the bottom', (
    tester,
  ) async {
    await openSheet(tester, store: MemoryPickStore({1: 'ATL', 2: 'GB'}));
    await jumpTo(tester, 3);

    final bothUsed = find.byKey(const Key('game-ATL-GB'));
    expect(bothUsed, findsNothing); // built lazily, below the fold
    await tester.scrollUntilVisible(bothUsed, 400);
    await tester.pumpAndSettle();
    expect(bothUsed, findsOneWidget);
    expect(cardOpacity(tester, const Key('game-ATL-GB')), 0.45);

    // It is the last card in the list: nothing follows it.
    final list = find.byKey(const Key('matchup-list'));
    for (var i = 0; i < 4; i++) {
      await tester.drag(list, const Offset(0, -800));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final cards = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('game-'),
    );
    final built = cards.evaluate().toList();
    expect(built.last.widget.key, const Key('game-ATL-GB'));
    final bottom = tester.getRect(bothUsed).bottom;
    for (final card in built) {
      if (card.widget.key == const Key('game-ATL-GB')) continue;
      expect(tester.getRect(find.byWidget(card.widget)).top, lessThan(bottom));
      expect(
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.byWidget(card.widget),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        1,
      );
    }
    expect(find.text(usedFooter), findsOneWidget);

    // Neither team can be picked.
    await tapTeam(tester, 'ATL');
    await tapTeam(tester, 'GB');
    expect(teamIsSelected(tester, 'ATL'), isFalse);
    expect(teamIsSelected(tester, 'GB'), isFalse);
  });

  testWidgets('future weeks show matchups before earlier picks are in', (
    tester,
  ) async {
    await openSheet(tester);
    await jumpTo(tester, 17);
    await tester.tap(find.byKey(const Key('next-week')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('week-title'))).data,
      'Week 18',
    );
    final missing = [
      for (var week = 1; week < 18; week++) 'Week $week',
    ].join(', ');
    expect(find.text("You haven't picked for $missing yet."), findsOneWidget);
    expect(find.byKey(const Key('matchup-list')), findsOneWidget);
    expect(find.byKey(const Key('spread-source')), findsNothing);

    await tapTeam(tester, 'MIN');
    expect(teamIsSelected(tester, 'MIN'), isFalse);
    expect(find.text("You haven't picked for $missing yet."), findsNWidgets(2));

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    final week18Missing = [
      for (var week = 1; week < 18; week++) 'Week $week',
    ].join(', ');
    expect(
      find.text("You haven't picked for $week18Missing yet."),
      findsOneWidget,
    );
    expect(find.text('—'), findsNothing);
    expect(find.text('at'), findsWidgets);
  });

  testWidgets('a caught-up sheet can look ahead but still cannot pick', (
    tester,
  ) async {
    await openSheet(
      tester,
      store: MemoryPickStore({
        1: 'NE',
        2: 'GB',
        3: 'KC',
        4: 'DAL',
        5: 'PHI',
        6: 'IND',
        7: 'HOU',
        8: 'CAR',
        9: 'BUF',
        10: 'SEA',
        11: 'BUF',
        12: 'KC',
        13: 'KC',
        14: 'MIN',
        15: 'SF',
        16: 'HOU',
        17: 'BAL',
      }),
    );
    await jumpTo(tester, 18);
    expect(find.byKey(const Key('still-open')), findsNothing);
    expect(
      find.text('Week 18 — look only, not open for picks.'),
      findsOneWidget,
    );

    await tapTeam(tester, 'MIN');
    expect(teamIsSelected(tester, 'MIN'), isFalse);
    expect(
      find.text('Week 18 — look only, not open for picks.'),
      findsNWidgets(2),
    );
  });

  testWidgets('week 17 shows week 16 records, spreads, and the away line', (
    tester,
  ) async {
    await openSheet(tester);
    await jumpTo(tester, 17);

    expect(
      find.text(
        'Spreads from Covers.com (majority line across sportsbooks), '
        'updated Dec 29, 10:28 AM ET',
      ),
      findsOneWidget,
    );
    final card = find.byKey(const Key('game-BAL-CIN'));
    await tester.scrollUntilVisible(card, 400);
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: card, matching: find.textContaining('Ravens (5-9-1)')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.textContaining('Bengals (10-5)')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('+8.5')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('W 23-20 at home')),
      findsOneWidget,
    );
    expect(find.textContaining('FINAL'), findsNothing);
  });

  testWidgets('a final matchup shows the underdog-favorite score', (
    tester,
  ) async {
    await openSheet(tester);
    final melbourne = find.byKey(const Key('game-SF-LAR'));
    await tester.scrollUntilVisible(melbourne, 400);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: melbourne,
        matching: find.text('Final: 49ers 27 - Rams 7 · Melbourne'),
      ),
      findsOneWidget,
    );

    await jumpTo(tester, 12);
    final thanksgiving = find.byKey(const Key('game-CHI-DET'));
    await tester.scrollUntilVisible(thanksgiving, 400);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: thanksgiving,
        matching: find.text('Final: Lions 35 - Bears 39'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a past week has no spread source note', (tester) async {
    await openSheet(tester);
    await jumpTo(tester, 6);
    expect(find.byKey(const Key('spread-source')), findsNothing);
  });

  testWidgets('every posted week lays out on a phone', (tester) async {
    await openSheet(tester);
    for (var week = 1; week <= 18; week++) {
      await jumpTo(tester, week);
      final list = find.byKey(const Key('matchup-list'));
      if (list.evaluate().isEmpty) continue;
      for (var pass = 0; pass < 8; pass++) {
        await tester.drag(list, const Offset(0, -700));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a favorite sorts above the spread and stays filled', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await openSheet(
      tester,
      store: SharedPreferencesPickStore(),
      favorites: SharedPreferencesFavoriteStore(),
    );

    final jetsStar = find.byKey(const Key('favorite-NYJ'));
    await tester.scrollUntilVisible(jetsStar, 400);
    await tester.tap(jetsStar);
    await tester.pumpAndSettle();
    expect(teamIsSelected(tester, 'NYJ'), isFalse);
    await tester.scrollUntilVisible(find.byKey(const Key('favorite-NYJ')), 400);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('favorite-NYJ')),
        matching: find.byIcon(Icons.star),
      ),
      findsOneWidget,
    );
    // Starred matchups float above the unused-favorite spread order.
    expect(
      tester.getTopLeft(find.byKey(const Key('game-NYJ-TEN'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('game-ARI-LAC'))).dy),
    );

    await tapTeam(tester, 'NE');
    await tester.pumpAndSettle();
    // The current pick floats above starred matchups.
    expect(
      tester.getTopLeft(find.byKey(const Key('game-NE-SEA'))).dy,
      lessThan(tester.getTopLeft(find.byKey(const Key('game-NYJ-TEN'))).dy),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await openSheet(
      tester,
      store: SharedPreferencesPickStore(),
      favorites: SharedPreferencesFavoriteStore(),
    );
    final starred = find.byKey(const Key('favorite-NYJ'));
    await tester.scrollUntilVisible(starred, 400);
    expect(
      find.descendant(of: starred, matching: find.byIcon(Icons.star)),
      findsOneWidget,
    );

    await tester.tap(starred);
    await tester.pumpAndSettle();
    final hollow = find.byKey(const Key('favorite-NYJ'));
    await tester.scrollUntilVisible(hollow, 400);
    expect(
      find.descendant(of: hollow, matching: find.byIcon(Icons.star_border)),
      findsOneWidget,
    );
  });

  testWidgets('tapping a selected team clears only that week', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await openSheet(tester, store: SharedPreferencesPickStore());

    await tapTeam(tester, 'SEA');
    expect(find.text('Enter the team you picked for Week 1'), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const Key('team-SEA')), 400);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await openSheet(tester, store: SharedPreferencesPickStore());
    await tester.scrollUntilVisible(find.byKey(const Key('team-SEA')), 400);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('team-SEA')),
        matching: find.byIcon(Icons.check),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('next-week')));
    await tester.pumpAndSettle();
    final arizona = find.byKey(const Key('team-ARI'));
    await revealKey(tester, const Key('team-ARI'));
    await tester.tap(arizona);
    await tester.pumpAndSettle();
    await revealKey(tester, const Key('team-ARI'));
    expect(
      find.descendant(
        of: find.byKey(const Key('team-ARI')),
        matching: find.byIcon(Icons.close),
      ),
      findsOneWidget,
    );

    await jumpTo(tester, 1);
    await tapTeam(tester, 'SEA');
    expect(find.byIcon(Icons.check), findsNothing);
    expect(teamIsSelected(tester, 'SEA'), isFalse);

    await jumpTo(tester, 2);
    await tester.scrollUntilVisible(find.byKey(const Key('team-ARI')), 400);
    expect(
      find.descendant(
        of: find.byKey(const Key('team-ARI')),
        matching: find.byIcon(Icons.close),
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await openSheet(tester, store: SharedPreferencesPickStore());
    expect(find.byIcon(Icons.check), findsNothing);
    expect(teamIsSelected(tester, 'SEA'), isFalse);

    await jumpTo(tester, 2);
    await tester.scrollUntilVisible(find.byKey(const Key('team-ARI')), 400);
    expect(
      find.descendant(
        of: find.byKey(const Key('team-ARI')),
        matching: find.byIcon(Icons.close),
      ),
      findsOneWidget,
    );
  });
}

const String usedFooter =
    "A team you've already used can't be picked again. "
    'A game where both teams are used is shown grayed out at the bottom.';
