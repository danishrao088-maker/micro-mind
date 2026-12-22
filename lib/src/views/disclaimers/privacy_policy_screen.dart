import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/content_view_model.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final content = context.watch<ContentViewModel>().content;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy policy')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            content.privacyPolicy,
            style: const TextStyle(color: Colors.white70, height: 1.6),
          ),
          const SizedBox(height: 24),
          Text(
            content.medical,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
