import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/health_view_model.dart';
import '../../viewmodels/kitchen_view_model.dart';
import '../../viewmodels/notification_view_model.dart';
import '../authentication/login_screen.dart';
import '../disclaimers/privacy_policy_screen.dart';
import '../health/profile_form_screen.dart';
import '../kitchen/collection_screen.dart';
import '../notifications/notifications_screen.dart';
import '../plan/plan_screen.dart';

class ProfilePage extends StatelessWidget with ThemeColors {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().currentUser;
    final kitchen = context.watch<KitchenViewModel>();
    final health = context.watch<HealthViewModel>().profile;
    final unread = context.watch<NotificationViewModel>().unreadCount;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : 'Food lover';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 43,
                  backgroundColor: purple,
                  child: Text(
                    name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user?.email ?? 'Signed-in profile',
                  style: TextStyle(color: Colors.grey.shade400),
                ),
                const SizedBox(height: 15),
                OutlinedButton.icon(
                  onPressed: () => _editProfile(context, name),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit name'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _section('Health'),
          _tile(
            context,
            Icons.monitor_heart_outlined,
            'Health profile',
            health == null
                ? 'Age, height, weight, goal and conditions'
                : 'BMI ${health.bmi.toStringAsFixed(1)}  •  '
                    '${health.goal.label}',
            () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const ProfileFormScreen(),
              ),
            ),
          ),
          _tile(
            context,
            Icons.calendar_month,
            'My 7-day plan',
            'Diet and exercise',
            () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const PlanScreen()),
            ),
          ),
          const SizedBox(height: 16),
          _section('My kitchen'),
          if (kitchen.syncError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Kitchen sync issue: ${kitchen.syncError}',
                style: TextStyle(color: Colors.orange.shade300),
              ),
            ),
          _tile(
            context,
            Icons.bookmark_outline,
            'Saved recipes',
            '${kitchen.items('saved').length} saved',
            () => _openCollection(context, 'Saved recipes', 'saved', 'Recipe'),
          ),
          _tile(
            context,
            Icons.history,
            'Cooking history',
            '${kitchen.items('history').length} cooked',
            () =>
                _openCollection(context, 'Cooking history', 'history', 'Dish'),
          ),
          _tile(
            context,
            Icons.inventory_2_outlined,
            'My pantry',
            '${kitchen.items('pantry').length} ingredients',
            () => _openCollection(context, 'My pantry', 'pantry', 'Ingredient'),
          ),
          _tile(
            context,
            Icons.restaurant_menu,
            'Meal plan',
            '${kitchen.items('meal_plan').length} planned meals',
            () => _openCollection(context, 'Meal plan', 'meal_plan', 'Meal'),
          ),
          const SizedBox(height: 16),
          _section('Preferences'),
          _tile(
            context,
            Icons.favorite_outline,
            'Dietary preferences',
            '${kitchen.items('dietary').length} preferences',
            () => _openCollection(
                context, 'Dietary preferences', 'dietary', 'Preference'),
          ),
          _tile(
            context,
            Icons.notifications_none,
            'Notifications',
            unread == 0 ? 'View your notification inbox' : '$unread unread',
            () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
          ),
          const SizedBox(height: 16),
          _section('Privacy'),
          _tile(
            context,
            Icons.privacy_tip_outlined,
            'Privacy policy',
            'What is stored and what is not',
            () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PrivacyPolicyScreen(),
              ),
            ),
          ),
          if (health != null)
            _tile(
              context,
              Icons.delete_outline,
              'Delete health data',
              'Remove your health profile and plan',
              () => _deleteHealthData(context),
            ),
          const SizedBox(height: 16),
          _section('Support'),
          _tile(
            context,
            Icons.help_outline,
            'Help & support',
            'How to use your recipe and kitchen lists',
            () => _showHelp(context),
          ),
          _tile(
            context,
            Icons.info_outline,
            'About NutriScan AI',
            'Version 1.0.0',
            () => showAboutDialog(
              context: context,
              applicationName: 'NutriScan AI',
              applicationVersion: '1.0.0',
              applicationLegalese: 'Food planning and recipe discovery.',
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => _confirmSignOut(context),
            icon: const Icon(Icons.logout, color: AppColors.pink),
            label: const Text('Sign out'),
          ),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
      );

  Widget _tile(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: orange),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }

  void _openCollection(
    BuildContext context,
    String title,
    String key,
    String hint,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CollectionScreen(title: title, listKey: key, addHint: hint),
      ),
    );
  }

  Future<void> _editProfile(BuildContext context, String currentName) async {
    var enteredName = currentName == 'Food lover' ? '' : currentName;
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit profile name'),
        content: TextFormField(
          initialValue: enteredName,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onChanged: (value) => enteredName = value,
          onFieldSubmitted: (value) => Navigator.pop(context, value),
          decoration: const InputDecoration(labelText: 'Display name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, enteredName),
              child: const Text('Save')),
        ],
      ),
    );
    if (name == null || !context.mounted) return;
    if (name.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a name before saving.')),
      );
      return;
    }
    try {
      await context.read<AuthViewModel>().updateDisplayName(name.trim());
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile name updated.')),
      );
    } on FirebaseAuthException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Unable to update your name.')),
      );
    } on Exception catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update your name: $error')),
      );
    }
  }

  Future<void> _deleteHealthData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete health data?'),
        content: const Text(
          'Your health profile and 7-day plan are removed from this phone and '
          'from the cloud. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<HealthViewModel>().deleteHealthData();
      messenger.showSnackBar(
        const SnackBar(content: Text('Health data deleted.')),
      );
    } on Object catch (error) {
      debugPrint('Health data not deleted: $error');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not delete. Check your connection.'),
        ),
      );
    }
  }

  void _showHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Help & support'),
        content: const Text(
          'Search for recipes by name or ingredient. Save a recipe from its '
          'details, add ingredients to your pantry or grocery list, and use '
          'the meal plan and cooking history lists to keep track of your meals.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final authViewModel = context.read<AuthViewModel>();
      final notificationViewModel = context.read<NotificationViewModel>();
      await authViewModel.signOut();
      if (!context.mounted) return;
      try {
        await notificationViewModel.addNotification(
          'Signed out',
          'You signed out successfully.',
        );
      } catch (error) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('Signed out, but could not save notification: $error'),
          ),
        );
      }
      if (!context.mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } on FirebaseAuthException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Unable to sign out.')),
      );
    }
  }
}
