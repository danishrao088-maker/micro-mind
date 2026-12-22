import 'dart:convert';
import 'dart:io';

import 'package:MicroMinds/src/models/app_content.dart';
import 'package:flutter_test/flutter_test.dart';

/// The admin panel edits copies of the app's defaults; they must stay equal.
void main() {
  test('admin panel starts from the same foods as the app', () {
    expect(
      File('admin/foods.json').readAsStringSync(),
      File('assets/data/foods.json').readAsStringSync(),
    );
  });

  test('admin panel starts from the same text as the app', () {
    final file = File('admin/content.json');
    if (Platform.environment['UPDATE_ADMIN_DEFAULTS'] == '1') {
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(const AppContent().toJson())}\n',
      );
    }
    expect(jsonDecode(file.readAsStringSync()), const AppContent().toJson());
  });
}
