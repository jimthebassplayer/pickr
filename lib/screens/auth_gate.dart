import 'package:flutter/material.dart';

import '../league/league_repository.dart';
import 'leagues_screen.dart';
import 'sign_in_screen.dart';

/// Sign-in when signed out, the league list when signed in.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.repository,
    required this.onOpenSheet,
  });

  final LeagueRepository repository;
  final void Function(BuildContext context, LeagueSummary? league) onOpenSheet;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: repository.emailChanges,
      initialData: repository.currentEmail,
      builder: (context, snapshot) {
        final email = snapshot.data;
        if (email == null) {
          return SignInScreen(
            key: const Key('sign-in-screen'),
            repository: repository,
            onPersonal: () => onOpenSheet(context, null),
          );
        }
        return LeaguesScreen(
          key: ValueKey('leagues-$email'),
          repository: repository,
          onOpenSheet: (league) => onOpenSheet(context, league),
        );
      },
    );
  }
}
