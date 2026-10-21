import 'package:supabase_flutter/supabase_flutter.dart';

import 'league_repository.dart';

/// [LeagueRepository] backed by Supabase (email one-time code + RPCs).
class SupabaseLeagueRepository implements LeagueRepository {
  SupabaseLeagueRepository(this._client);

  final SupabaseClient _client;

  @override
  String? get currentEmail => _client.auth.currentUser?.email;

  @override
  Stream<String?> get emailChanges =>
      _client.auth.onAuthStateChange.map((state) => state.session?.user.email);

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on LeagueException {
      rethrow;
    } on AuthException catch (error) {
      throw LeagueException(friendlyLeagueError(error.message));
    } on PostgrestException catch (error) {
      throw LeagueException(
        friendlyLeagueError('${error.code} ${error.message}'),
      );
    } catch (error) {
      throw LeagueException(friendlyLeagueError(error.toString()));
    }
  }

  @override
  Future<void> sendCode(String email) => _guard(
    () =>
        _client.auth.signInWithOtp(email: email.trim(), shouldCreateUser: true),
  );

  @override
  Future<void> verifyCode(String email, String code) => _guard(() async {
    await _client.auth.verifyOTP(
      email: email.trim(),
      token: code.trim(),
      type: OtpType.email,
    );
  });

  @override
  Future<void> signOut() => _guard(() => _client.auth.signOut());

  LeagueSummary _fromRow(Map<String, dynamic> row) {
    final league = row['leagues'] as Map<String, dynamic>;
    return LeagueSummary(
      id: row['league_id'] as String,
      name: league['name'] as String,
      joinCode: league['join_code'] as String,
      role: row['role'] as String,
      displayName: row['display_name'] as String,
    );
  }

  Future<LeagueSummary> _membership(String leagueId) async {
    final row = await _client
        .from('league_members')
        .select('league_id, role, display_name, leagues(name, join_code)')
        .eq('league_id', leagueId)
        .eq('user_id', _client.auth.currentUser!.id)
        .single();
    return _fromRow(row);
  }

  @override
  Future<List<LeagueSummary>> myLeagues() => _guard(() async {
    final user = _client.auth.currentUser;
    if (user == null) return const [];
    final rows = await _client
        .from('league_members')
        .select('league_id, role, display_name, leagues(name, join_code)')
        .eq('user_id', user.id);
    final leagues = [for (final row in rows) _fromRow(row)];
    leagues.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return leagues;
  });

  @override
  Future<LeagueSummary> createLeague(String name, String displayName) =>
      _guard(() async {
        final id = await _client.rpc(
          'create_league',
          params: {'league_name': name.trim(), 'your_name': displayName.trim()},
        );
        return _membership(id as String);
      });

  @override
  Future<LeagueSummary> joinLeague(String code, String displayName) =>
      _guard(() async {
        final id = await _client.rpc(
          'join_league',
          params: {'code': code.trim(), 'your_name': displayName.trim()},
        );
        return _membership(id as String);
      });
}
