// End-to-end against the LOCAL Supabase stack: signs in with an emailed code
// (read from local Mailpit), then joins a league by code.
//
//   flutter test integration_test/join_league_e2e_test.dart -d <device> \
//     --dart-define-from-file=config/local.json \
//     --dart-define=E2E_EMAIL=bo@pickr.test --dart-define=E2E_JOIN_CODE=ABC123
//
// Mailpit must be reachable from the device at the Supabase host, port 54324.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:pickr/config.dart';
import 'package:pickr/main.dart' as app;

const _email = String.fromEnvironment('E2E_EMAIL');
const _joinCode = String.fromEnvironment('E2E_JOIN_CODE');
const _name = String.fromEnvironment('E2E_NAME', defaultValue: 'Bo');

Future<String> _codeFromMailpit(String email) async {
  final host = Uri.parse(AppConfig.supabaseUrl).host;
  for (var attempt = 0; attempt < 20; attempt++) {
    final response = await http.get(
      Uri.parse('http://$host:54324/api/v1/messages'),
    );
    final messages = (jsonDecode(response.body)['messages'] as List);
    for (final message in messages) {
      final to = (message['To'] as List).first['Address'];
      if (to == email) {
        final match = RegExp(r'\b(\d{6})\b').firstMatch(message['Snippet']);
        if (match != null) return match.group(1)!;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  throw StateError('No code email for $email');
}

Future<void> _settle(WidgetTester tester, Finder until) async {
  for (var i = 0; i < 40 && until.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign in with a code and join a league', (tester) async {
    expect(_email, isNotEmpty, reason: 'pass --dart-define=E2E_EMAIL');
    expect(_joinCode, isNotEmpty, reason: 'pass --dart-define=E2E_JOIN_CODE');
    await app.main();
    await _settle(tester, find.byKey(const Key('email-field')));

    await tester.enterText(find.byKey(const Key('email-field')), _email);
    await tester.tap(find.byKey(const Key('send-code')));
    await _settle(tester, find.byKey(const Key('code-field')));

    final code = await _codeFromMailpit(_email);
    await tester.enterText(find.byKey(const Key('code-field')), code);
    await tester.tap(find.byKey(const Key('verify-code')));
    await _settle(tester, find.byKey(const Key('join-league')));
    expect(find.text('My leagues'), findsOneWidget);

    await tester.tap(find.byKey(const Key('join-league')));
    await _settle(tester, find.byKey(const Key('join-code-field')));
    await tester.enterText(find.byKey(const Key('join-code-field')), 'QQQ000');
    await tester.enterText(find.byKey(const Key('join-name-field')), _name);
    await tester.tap(find.byKey(const Key('join-submit')));
    await _settle(tester, find.byKey(const Key('form-error')));
    expect(
      find.text('No league has that code. Check it and try again.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('join-code-field')), _joinCode);
    await tester.tap(find.byKey(const Key('join-submit')));
    await _settle(tester, find.byKey(const Key('create-league')));
    expect(find.text('My leagues'), findsOneWidget);
    expect(find.textContaining('$_name · code $_joinCode'), findsOneWidget);
  });
}
