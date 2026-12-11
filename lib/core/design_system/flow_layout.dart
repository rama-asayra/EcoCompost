import 'package:flutter/material.dart';

import 'shell.dart';
import 'tokens.dart';

class EcoFlowLayout extends StatelessWidget {
  const EcoFlowLayout({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.footer,
  });

  final String title;
  final Widget child;
  final Widget? footer;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: EcoAppBar(title: title, brand: true, actions: actions),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(EcoSpace.md),
                sliver: SliverFillRemaining(
                  hasScrollBody: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: footer == null
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.spaceBetween,
                    children: [
                      child,
                      if (footer != null)
                        Padding(
                          padding: const EdgeInsets.only(top: EcoSpace.lg),
                          child: footer,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class EcoFlowCard extends StatelessWidget {
  const EcoFlowCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: EcoSpace.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: EcoSpace.sm),
          child,
        ],
      ],
    ),
  );
}

class EcoPasswordField extends StatefulWidget {
  const EcoPasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.showLabel,
    required this.hideLabel,
    this.validator,
    this.onSubmitted,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String label, showLabel, hideLabel;
  final FormFieldValidator<String>? validator;
  final VoidCallback? onSubmitted;
  final bool enabled;

  @override
  State<EcoPasswordField> createState() => _EcoPasswordFieldState();
}

class _EcoPasswordFieldState extends State<EcoPasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    enabled: widget.enabled,
    obscureText: _hidden,
    autocorrect: false,
    enableSuggestions: false,
    validator: widget.validator,
    textInputAction: widget.onSubmitted == null
        ? TextInputAction.next
        : TextInputAction.done,
    onFieldSubmitted: widget.onSubmitted == null
        ? null
        : (_) => widget.onSubmitted!(),
    decoration: InputDecoration(
      labelText: widget.label,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: _hidden ? widget.showLabel : widget.hideLabel,
        onPressed: widget.enabled
            ? () => setState(() => _hidden = !_hidden)
            : null,
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
  );
}
