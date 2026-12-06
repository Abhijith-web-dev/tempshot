import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../features/dashboard/providers/screenshot_list_provider.dart';
import '../../core/services/gallery_service.dart';

/// Displays the legal Terms & Conditions dialog requiring explicit user
/// consent that all file deletions happen strictly by the user's own
/// permission and responsibility. Returns `true` if accepted.
Future<bool> showTermsConsentDialog(
  BuildContext context,
  WidgetRef ref, {
  bool readOnly = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: readOnly,
    builder: (ctx) => _TermsConsentDialog(readOnly: readOnly),
  );
  if (result == true && !readOnly) {
    await ref.read(termsAcceptedProvider.notifier).accept();
    return true;
  }
  return result == true;
}

/// Shared scan gate: verifies Terms & Conditions are accepted before allowing
/// any manual or full-phone screenshot scan. If skipped previously, prompts the
/// user again and only starts scanning once they explicitly agree.
Future<ScanProgress?> ensureTermsAndScan(
  BuildContext context,
  WidgetRef ref, {
  bool fullRescan = false,
}) async {
  var accepted = await ref.read(scanControllerProvider.notifier).hasAcceptedTerms();
  if (!accepted) {
    if (!context.mounted) return null;
    accepted = await showTermsConsentDialog(context, ref);
    if (!accepted) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please accept the Terms & Conditions to enable screenshot scanning.',
            ),
          ),
        );
      }
      return null;
    }
  }
  return ref
      .read(scanControllerProvider.notifier)
      .scanNow(fullRescan: fullRescan);
}

class _TermsConsentDialog extends StatefulWidget {
  const _TermsConsentDialog({required this.readOnly});

  final bool readOnly;

  @override
  State<_TermsConsentDialog> createState() => _TermsConsentDialogState();
}

class _TermsConsentDialogState extends State<_TermsConsentDialog> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _checked = widget.readOnly;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Row(
        children: [
          const Icon(LucideIcons.shieldCheck, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Terms & Deletion Consent',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Before scanning your device screenshots, please review and agree to these legal terms:',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            const _TermPoint(
              title: '1. User-Controlled Deletion Only',
              body:
                  'tempshot never deletes your photos or screenshots automatically on its own. Files are only queued or removed when you explicitly swipe, tap Delete, and confirm the Android system permission prompt.',
            ),
            const SizedBox(height: 8),
            const _TermPoint(
              title: '2. Your Own Permission & Responsibility',
              body:
                  'By approving deletion, you confirm that you have reviewed the selected files and accept full responsibility for removing them. tempshot and its developer are not liable for data deleted by your permission.',
            ),
            const SizedBox(height: 8),
            const _TermPoint(
              title: '3. 100% On-Device Privacy',
              body:
                  'All OCR, AI classification, and duplicate detection run locally on your phone. No screenshots or extracted text are uploaded to any cloud server.',
            ),
            const SizedBox(height: 12),
            if (!widget.readOnly)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _checked,
                onChanged: (v) => setState(() => _checked = v ?? false),
                title: Text(
                  'I agree that all deletions occur only by my own permission and responsibility.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(LucideIcons.checkCircle2, size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Accepted • Scanning is enabled.',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: widget.readOnly
          ? [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Close'),
              ),
            ]
          : [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Skip for Now'),
              ),
              FilledButton(
                onPressed: _checked
                    ? () => Navigator.of(context).pop(true)
                    : null,
                child: const Text('I Agree & Continue'),
              ),
            ],
    );
  }
}

class _TermPoint extends StatelessWidget {
  const _TermPoint({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          body,
          style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
        ),
      ],
    );
  }
}
