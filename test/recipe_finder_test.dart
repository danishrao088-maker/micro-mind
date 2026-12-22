import 'package:MicroMinds/src/viewmodels/recipe_finder_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('needs two different ingredients', () async {
    final model =
        RecipeFinderViewModel(ai: fakeAi(null), store: FakeCloudStore());
    model.addIngredients('Chicken, chicken, ');
    expect(model.ingredients, ['Chicken']);
    expect(model.canSearch, isFalse);
    model.addIngredients('tomato');
    expect(model.canSearch, isTrue);
  });

  test('lists what is really missing and puts the closest recipe first',
      () async {
    final model = RecipeFinderViewModel(
      ai: fakeAi(recipeReply()),
      store: FakeCloudStore(),
    )..addIngredients('chicken, tomato');
    await model.search();
    expect(model.error, isNull);
    expect(model.recipes.map((recipe) => recipe.title),
        ['Tomato Omelette', 'Chicken Karahi']);
    expect(model.recipes.first.missing, isEmpty);
    expect(model.recipes.last.missing.map((item) => item.name),
        ['Ginger', 'Yogurt']);
  });

  test('ratings are stored on the phone and sent with the next search',
      () async {
    final first = RecipeFinderViewModel(
      ai: fakeAi(recipeReply()),
      store: FakeCloudStore(),
    );
    await first.rate('Aloo Gosht', true);
    await first.rate('Karela Fry', false);
    await first.rate('Haleem', true);
    await first.rate('Haleem', true);
    expect(first.ratingOf('Haleem'), isNull);

    final requests = <Map<String, dynamic>>[];
    final second = RecipeFinderViewModel(
      ai: fakeAi(recipeReply(), requests: requests),
      store: FakeCloudStore(),
    )..addIngredients('chicken, tomato');
    await pumpEventQueue();
    expect(second.ratingOf('Karela Fry'), isFalse);
    await second.search();
    final prompt = requests.single['messages'].toString();
    expect(prompt, contains('I liked: Aloo Gosht'));
    expect(prompt, contains('disliked them: Karela Fry'));
  });

  test('shows a message when Groq is busy', () async {
    final model = RecipeFinderViewModel(
      ai: fakeAi(null, status: 429),
      store: FakeCloudStore(),
    )..addIngredients('chicken, tomato');
    await model.search();
    expect(model.error, isNotEmpty);
    expect(model.isLoading, isFalse);
  });
}
