import 'package:flutter/material.dart';

import '../league/league_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/form_bits.dart';
import 'create_league_screen.dart';
import 'join_league_screen.dart';

/// The signed-in home: the user's leagues, plus the personal sheet.
class LeaguesScreen extends StatefulWidget {
  const LeaguesScreen({
    super.key,
    required this.repository,
    required this.onOpenSheet,
  });

  final LeagueRepository repository;

  /// Opens the survivor sheet. League is null for the personal sheet.
  /// League picks aren't wired yet, so a league opens the same sheet.
  final void Function(LeagueSummary? league) onOpenSheet;

  @override
  State<LeaguesScreen> createState() => _LeaguesScreenState();
}

class _LeaguesScreenState extends State<LeaguesScreen> {
  late Future<List<LeagueSummary>> _leagues;

  @override
  void initState() {
    super.initState();
    _leagues = widget.repository.myLeagues();
  }

  void _reload() {
    final next = widget.repository.myLeagues();
    setState(() {
      _leagues = next;
    });
  }

  Future<void> _open(Widget screen) async {
    final changed = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (changed == true) _reload();
  }

  Future<void> _signOut() async {
    try {
      await widget.repository.signOut();
    } on LeagueException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = widget.repository.currentEmail;
    return PickrPage(
      title: 'My leagues',
      showBack: false,
      trailing: TextButton(
        key: const Key('sign-out'),
        onPressed: _signOut,
        child: const Text('Sign out', style: TextStyle(color: AppColors.muted)),
      ),
      child: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await _leagues;
        },
        child: FutureBuilder<List<LeagueSummary>>(
          future: _leagues,
          builder: (context, snapshot) {
            final children = <Widget>[
              if (email != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Signed in as $email',
                    key: const Key('signed-in-as'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ];
            if (snapshot.connectionState != ConnectionState.done) {
              children.add(
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              );
            } else if (snapshot.hasError) {
              final error = snapshot.error;
              children.add(
                PickrError(
                  error is LeagueException
                      ? error.message
                      : 'Could not load your leagues.',
                ),
              );
            } else {
              final leagues = snapshot.data!;
              if (leagues.isEmpty) {
                children.add(
                  Text(
                    "You're not in a league yet. Create one or join with a code.",
                    key: const Key('no-leagues'),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                );
              }
              for (final league in leagues) {
                children.add(
                  _LeagueTile(
                    league: league,
                    onTap: () => widget.onOpenSheet(league),
                  ),
                );
              }
            }
            children.addAll([
              const SizedBox(height: 16),
              PickrButton(
                key: const Key('create-league'),
                label: 'Create a league',
                onPressed: () =>
                    _open(CreateLeagueScreen(repository: widget.repository)),
              ),
              const SizedBox(height: 10),
              PickrButton(
                key: const Key('join-league'),
                label: 'Join with a code',
                secondary: true,
                onPressed: () =>
                    _open(JoinLeagueScreen(repository: widget.repository)),
              ),
              const SizedBox(height: 24),
              _SheetTile(onTap: () => widget.onOpenSheet(null)),
              const SizedBox(height: 24),
            ]);
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: children,
            );
          },
        ),
      ),
    );
  }
}

class _LeagueTile extends StatelessWidget {
  const _LeagueTile({required this.league, required this.onTap});

  final LeagueSummary league;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: Key('league-${league.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(league.name, style: displayStyle(size: 26)),
                      const SizedBox(height: 4),
                      Text(
                        '${league.displayName}'
                        '${league.isAdmin ? ' · admin' : ''}'
                        ' · code ${league.joinCode}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetTile extends StatelessWidget {
  const _SheetTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.team,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: const Key('personal-sheet'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Personal sheet', style: displayStyle(size: 22)),
                    const SizedBox(height: 4),
                    Text(
                      'Your picks on this phone only.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}
