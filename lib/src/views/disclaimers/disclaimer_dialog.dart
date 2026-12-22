import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../viewmodels/content_view_model.dart';

/// Shows a disclaimer the user must answer. Returns true when they accept.
Future<bool> showDisclaimer(
  BuildContext context, {
  required String title,
  required String text,
  String? detail,
  String acceptLabel = 'I understand',
  bool canDecline = true,
}) async {
  final accepted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => PopScope(
      canPop: canDecline,
      child: AlertDialog(
        icon: const Icon(Icons.info_outline, color: AppColors.orange, size: 34),
        title: Text(title, textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 12),
                Text(
                  detail,
                  style: const TextStyle(color: Colors.white70, height: 1.45),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (canDecline)
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(acceptLabel),
          ),
        ],
      ),
    ),
  );
  return accepted ?? false;
}

/// Shows the medical disclaimer the first time a screen opens after launch.
Future<void> showLaunchDisclaimer(BuildContext context) async {
  final content = context.read<ContentViewModel>();
  if (content.launchDisclaimerShown) return;
  content.launchDisclaimerShown = true;
  await showDisclaimer(
    context,
    title: 'Medical disclaimer',
    text: content.content.medical,
    canDecline: false,
  );
}

/// The always-visible reminder on plan and nutrition screens.
class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.yellow.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.yellow.withValues(alpha: .35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.medical_information_outlined,
              color: AppColors.yellow,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(color: Colors.white70, height: 1.4),
              ),
            ),
          ],
        ),
      );
}
