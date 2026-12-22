import 'package:MicroMinds/src/views/Profile/profile.dart';
import 'package:MicroMinds/src/views/SearchScreen/searchpage.dart';
import 'package:MicroMinds/src/views/bottomBar.dart';
import 'package:MicroMinds/src/views/home/homepage.dart';
import 'package:MicroMinds/src/views/nutrition.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/app_state.dart';
import '../viewmodels/health_view_model.dart';
import 'disclaimers/disclaimer_dialog.dart';
import 'health/profile_form_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  final screens = [
    HomePage(),
    SearchPage(),
    NutritionPage(),
    ProfilePage(),
  ];

  late final HealthViewModel _health;
  bool _disclaimerDone = false;
  bool _profileOffered = false;

  @override
  void initState() {
    super.initState();
    _health = context.read<HealthViewModel>()..addListener(_offerProfile);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showLaunchDisclaimer(context);
      _disclaimerDone = true;
      _offerProfile();
    });
  }

  @override
  void dispose() {
    _health.removeListener(_offerProfile);
    super.dispose();
  }

  /// New users go to the health profile form once their data has loaded.
  void _offerProfile() {
    if (!mounted ||
        !_disclaimerDone ||
        _profileOffered ||
        !_health.needsProfile) {
      return;
    }
    _profileOffered = true;
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const ProfileFormScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final navigation = context.watch<NavigationViewModel>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: IndexedStack(
        index: navigation.currentIndex,
        children: screens,
      ),
      bottomNavigationBar: CustomBottomBar(
        currentIndex: navigation.currentIndex,
        onTap: (value) {
          context.read<NavigationViewModel>().setIndex(value);
        },
      ),
    );
  }
}
