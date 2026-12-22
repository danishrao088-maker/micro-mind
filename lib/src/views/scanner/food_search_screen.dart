import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/food_item.dart';
import '../../viewmodels/content_view_model.dart';
import 'food_detail_sheet.dart';

/// Manual fallback for the scanner: search the local nutrition database.
class FoodSearchScreen extends StatefulWidget {
  const FoodSearchScreen({super.key});

  @override
  State<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<FoodSearchScreen> {
  List<FoodItem>? _results;
  String _query = '';
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_search(''));
  }

  Future<void> _search(String query) async {
    _query = query;
    try {
      final results = await context.read<ContentViewModel>().searchFoods(query);
      if (mounted && query == _query) {
        setState(() {
          _results = results;
          _failed = false;
        });
      }
    } on Object catch (error) {
      debugPrint('Food search failed: $error');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Scaffold(
      appBar: AppBar(title: const Text('Fruits & vegetables')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: _search,
              decoration: const InputDecoration(
                hintText: 'Search, e.g. mango or bhindi',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: _failed
                ? const Center(
                    child: Text('The nutrition database could not be opened.'),
                  )
                : results == null
                    ? const Center(child: CircularProgressIndicator())
                    : results.isEmpty
                        ? const Center(
                            child:
                                Text('No fruit or vegetable with that name.'),
                          )
                        : ListView.builder(
                            itemCount: results.length,
                            itemBuilder: (context, index) {
                              final item = results[index];
                              return ListTile(
                                title: Text(
                                  item.name,
                                  style: const TextStyle(color: Colors.white),
                                ),
                                subtitle: Text(
                                  '${item.calories.round()} kcal per 100 g',
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => showFoodSheet(context, item),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
