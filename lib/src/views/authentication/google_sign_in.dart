import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodels/auth_view_model.dart';
import '../Navigation_Screen.dart';

/// Signs in with Google and opens the app. Used for both login and sign-up.
Future<void> continueWithGoogle(BuildContext context) async {
  final auth = context.read<AuthViewModel>();
  if (auth.isLoading) return;
  try {
    await auth.signInWithGoogle();
    if (!context.mounted) return;
    await Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(builder: (_) => const MainNavigation()),
      (_) => false,
    );
  } on FirebaseAuthException catch (error) {
    final message = auth.googleErrorMessage(error);
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
