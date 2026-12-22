import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../theme/app_theme.dart';
import '../../models/meal_model.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/content_view_model.dart';
import '../../viewmodels/kitchen_view_model.dart';
import '../../viewmodels/meal_view_model.dart';
import '../../viewmodels/notification_view_model.dart';
import '../notifications/notifications_screen.dart';
import '../plan/plan_screen.dart';
import '../recipes/recipe_detail_screen.dart';
import '../recipes/recipe_finder_screen.dart';
import '../scanner/food_search_screen.dart';
import '../scanner/scanner_screen.dart';
import '../kitchen/collection_screen.dart';
import '../chat.dart';
import '../../viewmodels/app_state.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final meals = context.read<MealViewModel>();
      if (mounted && meals.meals.isEmpty && !meals.isLoading) {
        meals.search('');
      }
    });
  }

  void _openCollection(String title, String key, String hint) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CollectionScreen(
          title: title,
          listKey: key,
          addHint: hint,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim().split(' ').first
        : 'Chef';
    final kitchen = context.watch<KitchenViewModel>();
    final mealState = context.watch<MealViewModel>();
    final announcement =
        context.watch<ContentViewModel>().content.announcement;
    final unread = context.watch<NotificationViewModel>().unreadCount;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => context.read<MealViewModel>().search(''),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _greeting(),
                          style: TextStyle(color: Colors.grey.shade400),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Hello, $name!',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 25,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Notifications',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.notifications_none),
                      ),
                      if (unread > 0)
                        Positioned(
                          top: 7,
                          right: 7,
                          child: CircleAvatar(
                            radius: 5,
                            backgroundColor: AppColors.orange,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (announcement.isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.campaign_outlined,
                      color: AppColors.orange,
                    ),
                    title: Text(
                      announcement,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Material(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => context.read<NavigationViewModel>().setIndex(1),
                  child: const Padding(
                    padding: EdgeInsets.all(17),
                    child: Row(
                      children: [
                        Icon(Icons.search, color: Colors.white70),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Search real recipes and ingredients',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ),
                        Icon(Icons.arrow_forward, color: AppColors.orange),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _SectionHeader(title: 'NutriScan AI'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ActionTile(
                    icon: Icons.center_focus_strong,
                    title: 'Scan food',
                    count: 0,
                    onTap: () => openScanner(context),
                  ),
                  _ActionTile(
                    icon: Icons.auto_awesome,
                    title: 'Cook with what I have',
                    count: 0,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const RecipeFinderScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.calendar_month,
                    title: 'My 7-day plan',
                    count: 0,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const PlanScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.eco_outlined,
                    title: 'Fruit & veg facts',
                    count: 0,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const FoodSearchScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              _SectionHeader(title: 'Your kitchen'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ActionTile(
                    icon: Icons.restaurant_menu,
                    title: 'Meal plan',
                    count: kitchen.items('meal_plan').length,
                    onTap: () => _openCollection(
                      'Meal plan',
                      'meal_plan',
                      'e.g. Vegetable soup',
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.shopping_basket_outlined,
                    title: 'Grocery list',
                    count: kitchen.items('grocery').length,
                    onTap: () => _openCollection(
                      'Grocery list',
                      'grocery',
                      'e.g. Tomatoes',
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.inventory_2_outlined,
                    title: 'Pantry',
                    count: kitchen.items('pantry').length,
                    onTap: () => _openCollection(
                      'My pantry',
                      'pantry',
                      'e.g. Rice',
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.fitness_center,
                    title: 'Workout',
                    count: kitchen.items('workout').length,
                    onTap: () => _openCollection(
                      'Workout notes',
                      'workout',
                      'e.g. Evening walk',
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.chat_bubble_outline,
                    title: 'Recipe helper',
                    count: 0,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AiChatScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _WaterCard(litres: kitchen.waterLitres),
              const SizedBox(height: 26),
              Row(
                children: [
                  const Expanded(child: _SectionHeader(title: 'Recipes')),
                  TextButton(
                    onPressed: () =>
                        context.read<NavigationViewModel>().setIndex(1),
                    child: const Text('Browse all'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (mealState.isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (mealState.errorMessage != null)
                _LoadError(
                  message: mealState.errorMessage!,
                  onRetry: () => mealState.search(''),
                )
              else if (mealState.meals.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 22),
                  child: Text(
                    'No recipes are available right now. Pull down to retry.',
                    style: TextStyle(color: Colors.white70),
                  ),
                )
              else
                ...mealState.meals.take(5).map(
                      (meal) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RecipeCard(meal: meal),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: (MediaQuery.sizeOf(context).width - 50) / 2,
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: AppColors.orange),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                if (count > 0)
                  Text('$count', style: const TextStyle(color: Colors.white54)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({required this.litres});

  final double litres;

  @override
  Widget build(BuildContext context) {
    final progress = (litres / 2.5).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.water_drop_outlined,
              color: AppColors.blue, size: 30),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Water today  •  ${litres.toStringAsFixed(2)} / 2.50 L',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 9),
                LinearProgressIndicator(value: progress, minHeight: 6),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Add 250 ml water',
            onPressed: () => _addWater(context),
            icon: const Icon(Icons.add_circle, color: AppColors.blue),
          ),
        ],
      ),
    );
  }

  Future<void> _addWater(BuildContext context) async {
    try {
      await context.read<KitchenViewModel>().addWater();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save water intake: $error')),
      );
    }
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.meal});

  final Meal meal;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => RecipeDetailScreen(meal: meal),
          ),
        ),
        child: SizedBox(
          height: 92,
          child: Row(
            children: [
              SizedBox(
                width: 92,
                child: meal.image.isEmpty
                    ? const Icon(Icons.restaurant, color: Colors.white54)
                    : Image.network(
                        meal.image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.restaurant,
                          color: Colors.white54,
                        ),
                      ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  meal.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Icon(Icons.chevron_right, color: Colors.white54),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(message, style: const TextStyle(color: Colors.white70)),
        trailing: IconButton(
          tooltip: 'Retry',
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
        ),
      );
}
