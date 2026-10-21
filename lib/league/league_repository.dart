/// A league the signed-in user belongs to.
class LeagueSummary {
  const LeagueSummary({
    required this.id,
    required this.name,
    required this.joinCode,
    required this.role,
    required this.displayName,
  });

  final String id;
  final String name;
  final String joinCode;
  final String role;
  final String displayName;

  bool get isAdmin => role == 'admin';
}

/// A message safe to show the user.
class LeagueException implements Exception {
  const LeagueException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sign-in and league calls. The app talks only to this, so tests use a fake
/// and other sign-in methods (Apple, Google) can be added behind it later.
abstract class LeagueRepository {
  /// Email of the signed-in user, or null.
  String? get currentEmail;

  /// Emits the signed-in email (or null) whenever auth changes.
  Stream<String?> get emailChanges;

  /// Emails a 6-digit sign-in code. Creates the account if it's new.
  Future<void> sendCode(String email);

  Future<void> verifyCode(String email, String code);

  Future<void> signOut();

  Future<List<LeagueSummary>> myLeagues();

  Future<LeagueSummary> createLeague(String name, String displayName);

  Future<LeagueSummary> joinLeague(String code, String displayName);
}

/// Turns a server error into something friendly.
String friendlyLeagueError(String raw) {
  final text = raw.toLowerCase();
  if (text.contains('no league with that code')) {
    return 'No league has that code. Check it and try again.';
  }
  if (text.contains('duplicate key') || text.contains('23505')) {
    return "You're already in that league.";
  }
  if (text.contains('closed to new members')) {
    return 'That league is closed to new members.';
  }
  if (text.contains('not signed in') || text.contains('jwt')) {
    return 'Your session ended. Sign in again.';
  }
  if (text.contains('token has expired') || text.contains('invalid')) {
    return "That code didn't work. Check it or send a new one.";
  }
  if (text.contains('socket') ||
      text.contains('connection') ||
      text.contains('failed host lookup')) {
    return "Can't reach the server. Check your connection.";
  }
  return 'Something went wrong. Try again.';
}
