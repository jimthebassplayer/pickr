import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../league/league_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/form_bits.dart';

/// Name + your display name, then shows the join code to share.
/// Pops with true once a league was created.
class CreateLeagueScreen extends StatefulWidget {
  const CreateLeagueScreen({super.key, required this.repository});

  final LeagueRepository repository;

  @override
  State<CreateLeagueScreen> createState() => _CreateLeagueScreenState();
}

class _CreateLeagueScreenState extends State<CreateLeagueScreen> {
  final _name = TextEditingController();
  final _displayName = TextEditingController();
  bool _busy = false;
  String? _error;
  LeagueSummary? _created;

  @override
  void dispose() {
    _name.dispose();
    _displayName.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_name.text.trim().isEmpty || _displayName.text.trim().isEmpty) {
      setState(() => _error = 'Enter a league name and your name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final league = await widget.repository.createLeague(
        _name.text,
        _displayName.text,
      );
      if (mounted) setState(() => _created = league);
    } on LeagueException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final created = _created;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(created != null);
      },
      child: PickrPage(
        title: created == null ? 'New league' : created.name,
        child: created == null ? _form() : _share(created),
      ),
    );
  }

  Widget _form() {
    return ListView(
      children: [
        PickrField(
          key: const Key('league-name-field'),
          controller: _name,
          label: 'League name',
          textCapitalization: TextCapitalization.words,
          maxLength: 60,
        ),
        const SizedBox(height: 12),
        PickrField(
          key: const Key('display-name-field'),
          controller: _displayName,
          label: 'Your name in the league',
          textCapitalization: TextCapitalization.words,
          maxLength: 40,
          onSubmitted: (_) => _create(),
        ),
        const SizedBox(height: 16),
        PickrButton(
          key: const Key('create-submit'),
          label: 'Create league',
          busy: _busy,
          onPressed: _create,
        ),
        PickrError(_error),
      ],
    );
  }

  Widget _share(LeagueSummary league) {
    final message =
        'Join my survivor league "${league.name}" in Pickr. '
        'Code: ${league.joinCode}';
    return ListView(
      children: [
        Text(
          'Share this code so friends can join.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.accent),
          ),
          alignment: Alignment.center,
          child: SelectableText(
            league.joinCode,
            key: const Key('join-code'),
            style: displayStyle(
              size: 48,
              weight: FontWeight.w700,
              color: AppColors.accent,
            ).copyWith(letterSpacing: 6),
          ),
        ),
        const SizedBox(height: 16),
        PickrButton(
          key: const Key('copy-code'),
          label: 'Copy code',
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: league.joinCode));
            if (!mounted) return;
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Code copied.')));
          },
        ),
        const SizedBox(height: 10),
        PickrButton(
          key: const Key('share-code'),
          label: 'Share',
          secondary: true,
          onPressed: () => SharePlus.instance.share(ShareParams(text: message)),
        ),
        const SizedBox(height: 10),
        TextButton(
          key: const Key('create-done'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Done', style: TextStyle(color: AppColors.muted)),
        ),
      ],
    );
  }
}
