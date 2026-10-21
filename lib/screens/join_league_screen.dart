import 'package:flutter/material.dart';

import '../league/league_repository.dart';
import '../widgets/form_bits.dart';

/// Join code + display name. Pops with true after joining.
class JoinLeagueScreen extends StatefulWidget {
  const JoinLeagueScreen({super.key, required this.repository});

  final LeagueRepository repository;

  @override
  State<JoinLeagueScreen> createState() => _JoinLeagueScreenState();
}

class _JoinLeagueScreenState extends State<JoinLeagueScreen> {
  final _code = TextEditingController();
  final _displayName = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Join codes are 6 characters.');
      return;
    }
    if (_displayName.text.trim().isEmpty) {
      setState(() => _error = 'Enter your name for the league.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final league = await widget.repository.joinLeague(
        code,
        _displayName.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Joined ${league.name}.')));
      Navigator.of(context).pop(true);
    } on LeagueException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PickrPage(
      title: 'Join a league',
      child: ListView(
        children: [
          PickrField(
            key: const Key('join-code-field'),
            controller: _code,
            label: 'Join code',
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
          ),
          const SizedBox(height: 12),
          PickrField(
            key: const Key('join-name-field'),
            controller: _displayName,
            label: 'Your name in the league',
            textCapitalization: TextCapitalization.words,
            maxLength: 40,
            onSubmitted: (_) => _join(),
          ),
          const SizedBox(height: 16),
          PickrButton(
            key: const Key('join-submit'),
            label: 'Join league',
            busy: _busy,
            onPressed: _join,
          ),
          PickrError(_error),
        ],
      ),
    );
  }
}
