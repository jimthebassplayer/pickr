import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pickr/league/league_repository.dart';
import 'package:pickr/main.dart';
import 'package:pickr/persistence/favorite_store.dart';
import 'package:pickr/persistence/pick_store.dart';

import 'fake_league_repository.dart';

void main() {
  Future<void> openApp(WidgetTester tester, FakeLeagueRepository repo) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      PickrApp(
        store: MemoryPickStore(),
        favorites: MemoryFavoriteStore(),
        leagues: repo,
      ),
    );
    await tester.pumpAndSettle();
  }

  test('friendly errors', () {
    expect(
      friendlyLeagueError('No league with that code'),
      'No league has that code. Check it and try again.',
    );
    expect(
      friendlyLeagueError('23505 duplicate key value violates'),
      "You're already in that league.",
    );
    expect(
      friendlyLeagueError('This league is closed to new members'),
      'That league is closed to new members.',
    );
    expect(friendlyLeagueError('???'), 'Something went wrong. Try again.');
  });

  testWidgets('sign in with an emailed code', (tester) async {
    final repo = FakeLeagueRepository();
    await openApp(tester, repo);

    expect(find.byKey(const Key('sign-in-screen')), findsOneWidget);
    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('email-field')), 'jim@x.com');
    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pumpAndSettle();
    expect(repo.sentTo, ['jim@x.com']);
    expect(
      find.text('We emailed a 6-digit code to jim@x.com.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('code-field')), '000000');
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pumpAndSettle();
    expect(
      find.text("That code didn't work. Check it or send a new one."),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.tap(find.byKey(const Key('verify-code')));
    await tester.pumpAndSettle();
    expect(find.text('My leagues'), findsOneWidget);
    expect(find.text('Signed in as jim@x.com'), findsOneWidget);
    expect(find.byKey(const Key('no-leagues')), findsOneWidget);
  });

  testWidgets('a network error shows on the sign-in form', (tester) async {
    final repo = FakeLeagueRepository();
    await openApp(tester, repo);
    await tester.enterText(
      find.byKey(const Key('email-field')),
      'offline@x.com',
    );
    await tester.tap(find.byKey(const Key('send-code')));
    await tester.pumpAndSettle();
    expect(
      find.text("Can't reach the server. Check your connection."),
      findsOneWidget,
    );
  });

  testWidgets('create a league shows the join code and lists it', (
    tester,
  ) async {
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    final repo = FakeLeagueRepository(signedInAs: 'jim@x.com');
    await openApp(tester, repo);

    await tester.tap(find.byKey(const Key('create-league')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a league name and your name.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('league-name-field')),
      'Family Pool',
    );
    await tester.enterText(find.byKey(const Key('display-name-field')), 'Jim');
    await tester.tap(find.byKey(const Key('create-submit')));
    await tester.pumpAndSettle();
    expect(find.text('XYZ789'), findsOneWidget);

    await tester.tap(find.byKey(const Key('copy-code')));
    await tester.pumpAndSettle();
    expect(clipboard, ['XYZ789']);
    expect(find.text('Code copied.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('create-done')));
    await tester.pumpAndSettle();
    expect(find.text('My leagues'), findsOneWidget);
    expect(find.text('Family Pool'), findsOneWidget);
    expect(find.textContaining('Jim · admin · code XYZ789'), findsOneWidget);
  });

  testWidgets('join a league, with friendly errors', (tester) async {
    final repo = FakeLeagueRepository(signedInAs: 'bo@x.com');
    await openApp(tester, repo);

    await tester.tap(find.byKey(const Key('join-league')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('join-code-field')), 'ABC');
    await tester.tap(find.byKey(const Key('join-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Join codes are 6 characters.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('join-code-field')), 'ZZZ999');
    await tester.enterText(find.byKey(const Key('join-name-field')), 'Bo');
    await tester.tap(find.byKey(const Key('join-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('No league has that code. Check it and try again.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('join-code-field')), 'abc123');
    await tester.tap(find.byKey(const Key('join-submit')));
    await tester.pumpAndSettle();
    expect(find.text('My leagues'), findsOneWidget);
    expect(find.text('Office Pool'), findsOneWidget);

    await tester.tap(find.byKey(const Key('join-league')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('join-code-field')), 'ABC123');
    await tester.enterText(find.byKey(const Key('join-name-field')), 'Bo');
    await tester.tap(find.byKey(const Key('join-submit')));
    await tester.pumpAndSettle();
    expect(find.text("You're already in that league."), findsOneWidget);
  });

  testWidgets('leagues and the personal sheet open the sheet; sign out', (
    tester,
  ) async {
    final repo = FakeLeagueRepository(
      signedInAs: 'jim@x.com',
      leagues: [
        const LeagueSummary(
          id: 'l1',
          name: 'Family Pool',
          joinCode: 'XYZ789',
          role: 'admin',
          displayName: 'Jim',
        ),
      ],
    );
    await openApp(tester, repo);

    await tester.tap(find.byKey(const Key('league-l1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sheet')), findsOneWidget);
    expect(find.text('SURVIVOR · FAMILY POOL'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sheet-back')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('personal-sheet')),
      200,
    );
    await tester.tap(find.byKey(const Key('personal-sheet')));
    await tester.pumpAndSettle();
    expect(find.text('SURVIVOR · PERSONAL'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sheet-back')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('sign-out')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sign-in-screen')), findsOneWidget);
  });

  testWidgets('the personal sheet works without signing in', (tester) async {
    await openApp(tester, FakeLeagueRepository());
    await tester.tap(find.byKey(const Key('personal-sheet-signed-out')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sheet')), findsOneWidget);
  });
}
