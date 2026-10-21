import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Text field in the sheet's dark style.
class PickrField extends StatelessWidget {
  const PickrField({
    super.key,
    required this.controller,
    required this.label,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.autofocus = false,
    this.onSubmitted,
    this.maxLength,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      autofocus: autofocus,
      autocorrect: false,
      maxLength: maxLength,
      onSubmitted: onSubmitted,
      style: const TextStyle(
        fontFamily: kBodyFont,
        fontSize: 17,
        color: AppColors.text,
      ),
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        labelStyle: const TextStyle(color: AppColors.muted),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.accent),
        ),
      ),
    );
  }
}

/// Full-width accent button. Shows a spinner while [busy].
class PickrButton extends StatelessWidget {
  const PickrButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.secondary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final style = FilledButton.styleFrom(
      backgroundColor: secondary ? AppColors.team : AppColors.accent,
      foregroundColor: secondary ? AppColors.text : AppColors.onAccent,
      disabledBackgroundColor: AppColors.team,
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: displayStyle(size: 20, color: AppColors.onAccent),
    );
    return FilledButton(
      style: style,
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : Text(label),
    );
  }
}

/// Error line under a form.
class PickrError extends StatelessWidget {
  const PickrError(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        message!,
        key: const Key('form-error'),
        style: const TextStyle(
          fontFamily: kBodyFont,
          fontSize: 15,
          color: Color(0xFFE8826B),
        ),
      ),
    );
  }
}

/// Screen frame: SURVIVOR label, big title, optional back button.
class PickrPage extends StatelessWidget {
  const PickrPage({
    super.key,
    required this.title,
    required this.child,
    this.showBack = true,
    this.trailing,
  });

  final String title;
  final Widget child;
  final bool showBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (showBack)
                    InkWell(
                      key: const Key('page-back'),
                      onTap: () => Navigator.of(context).maybePop(),
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.fromLTRB(0, 4, 8, 4),
                        child: Icon(
                          Icons.arrow_back,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Text('SURVIVOR', style: labelStyle(size: 12)),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: displayStyle(size: 42, weight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
