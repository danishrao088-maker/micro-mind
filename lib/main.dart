import 'dart:async';

import 'package:MicroMinds/firebase_options.dart';
import 'package:MicroMinds/src/views/splash/splashscreen.dart';
import 'package:MicroMinds/src/services/notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'src/services/ai_nutrition_service.dart';
import 'src/services/cloud_store.dart';
import 'src/services/food_database.dart';
import 'src/viewmodels/app_state.dart';
import 'src/viewmodels/auth_view_model.dart';
import 'src/viewmodels/content_view_model.dart';
import 'src/viewmodels/health_view_model.dart';
import 'src/viewmodels/kitchen_view_model.dart';
import 'src/viewmodels/meal_view_model.dart';
import 'src/viewmodels/notification_view_model.dart';
import 'src/viewmodels/recipe_finder_view_model.dart';
import 'theme/app_theme.dart';
import 'src/services/firebase_kitchen_store.dart';
import 'src/services/groq_chat_service.dart';
import 'src/services/meal_api_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  FirebaseMessagingService.registerBackgroundHandler();
  final notificationViewModel = NotificationViewModel();
  await notificationViewModel.initialize();
  final kitchenViewModel = KitchenViewModel(
    remoteStore: FirebaseKitchenStore(),
  );
  await kitchenViewModel.initialize();
  final store = FirestoreCloudStore();
  final ai = AiNutritionService(GroqChatService());
  final contentViewModel = ContentViewModel(
    store: store,
    foods: FoodDatabase(),
  );
  await contentViewModel.start();
  final healthViewModel = HealthViewModel(store: store, ai: ai)..start();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: notificationViewModel),
        ChangeNotifierProvider.value(value: kitchenViewModel),
        ChangeNotifierProvider.value(value: contentViewModel),
        ChangeNotifierProvider.value(value: healthViewModel),
        ChangeNotifierProvider(
          create: (_) => RecipeFinderViewModel(ai: ai, store: store),
        ),
        ChangeNotifierProvider(create: (_) => AuthViewModel()),
        ChangeNotifierProvider(
          create: (_) => MealViewModel(MealApiService()),
        ),
        ChangeNotifierProvider(create: (_) => PasswordVisibilityViewModel()),
        ChangeNotifierProvider(create: (_) => NavigationViewModel()),
        ChangeNotifierProvider(create: (_) => SearchViewModel()),
      ],
      child: const MyApp(),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      FirebaseMessagingService.instance.initialize(
        onNotification: notificationViewModel.addNotification,
      ),
    );
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NutriScan AI',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: scaffoldMessengerKey,
      theme: AppTheme.darkTheme.copyWith(
        useMaterial3: true, // Modern Material Design
        textTheme: TextTheme(
          displayLarge: GoogleFonts.poppins(
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
          headlineSmall: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
          bodyMedium: GoogleFonts.lato(fontSize: 14),
          bodySmall: GoogleFonts.lato(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
