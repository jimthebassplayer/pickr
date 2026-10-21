import 'dart:async';

import 'package:pickr/league/league_repository.dart';

/// In-memory [LeagueRepository] for widget tests.
class FakeLeagueRepository implements LeagueRepository {
  FakeLeagueRepository({String? signedInAs, List<LeagueSummary>? leagues})
    : _email = signedInAs,
      leagues = leagues ?? [];

  final _changes = StreamController<String?>.broadcast();
  String? _email;
  final List<LeagueSummary> leagues;

  /// The code [verifyCode] accepts.
  String validCode = '123456';

  /// Join codes that exist, mapped to league names.
  final Map<String, String> joinable = {'ABC123': 'Office Pool'};

  final List<String> sentTo = [];
  int _nextId = 1;

  @override
  String? get currentEmail => _email;

  @override
  Stream<String?> get emailChanges => _changes.stream;

  @override
  Future<void> sendCode(String email) async {
    if (email.contains('offline')) {
      throw const LeagueException(
        "Can't reach the server. Check your connection.",
      );
    }
    sentTo.add(email.trim());
  }

  @override
  Future<void> verifyCode(String email, String code) async {
    if (code != validCode) {
      throw LeagueException(
        friendlyLeagueError('Token has expired or is invalid'),
      );
    }
    _email = email.trim();
    _changes.add(_email);
  }

  @override
  Future<void> signOut() async {
    _email = null;
    _changes.add(null);
  }

  @override
  Future<List<LeagueSummary>> myLeagues() async => List.of(leagues);

  @override
  Future<LeagueSummary> createLeague(String name, String displayName) async {
    final league = LeagueSummary(
      id: 'league-${_nextId++}',
      name: name.trim(),
      joinCode: 'XYZ789',
      role: 'admin',
      displayName: displayName.trim(),
    );
    leagues.add(league);
    return league;
  }

  @override
  Future<LeagueSummary> joinLeague(String code, String displayName) async {
    final upper = code.trim().toUpperCase();
    final name = joinable[upper];
    if (name == null) {
      throw LeagueException(friendlyLeagueError('No league with that code'));
    }
    if (leagues.any((league) => league.joinCode == upper)) {
      throw LeagueException(friendlyLeagueError('23505 duplicate key value'));
    }
    final league = LeagueSummary(
      id: 'league-${_nextId++}',
      name: name,
      joinCode: upper,
      role: 'player',
      displayName: displayName.trim(),
    );
    leagues.add(league);
    return league;
  }
}
