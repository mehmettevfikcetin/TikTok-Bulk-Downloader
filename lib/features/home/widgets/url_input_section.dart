import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../common/split_button.dart';

class UrlInputSection extends StatelessWidget {
  const UrlInputSection({
    super.key,
    required this.controller,
    required this.canFetch,
    required this.enabled,
    required this.onFetch,
    required this.onPaste,
  });

  final TextEditingController controller;
  final bool canFetch;

  /// Whether the link can be changed.
  final bool enabled;
  final VoidCallback onFetch;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final field = TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.go,
      autocorrect: false,
      onSubmitted: canFetch ? (_) => onFetch() : null,
      decoration: InputDecoration(
        labelText: l10n.urlInputLabel,
        hintText: l10n.urlInputHint,
        // Above the link it would cross the edge of the field.
        floatingLabelBehavior: FloatingLabelBehavior.never,
        suffixIcon: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: IconButton(
            tooltip: l10n.paste,
            icon: const Icon(Icons.content_paste_rounded),
            onPressed: enabled ? onPaste : null,
          ),
        ),
      ),
    );
    final button = SplitButton(
      onPressed: canFetch ? onFetch : null,
      icon: Icons.search_rounded,
      label: l10n.fetchLinks,
    );
    return LayoutBuilder(
      builder: (context, area) => area.maxWidth >= 560
          ? Row(
              children: [
                Expanded(child: field),
                const SizedBox(width: 12),
                SizedBox(width: 240, child: button),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [field, const SizedBox(height: 10), button],
            ),
    );
  }
}
