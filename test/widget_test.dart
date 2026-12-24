import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:led_controller/core/storage.dart';
import 'package:led_controller/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Open the light controls and navigate to My devices', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MyApp(storage: Storage(prefs, Directory.systemTemp)),
    );
    expect(find.text('LED Remote'), findsOneWidget);
    expect(find.text('No device selected'), findsOneWidget);
    await tester.tap(find.byTooltip('Turn on'));
    await tester.pumpAndSettle();
    expect(find.text('My devices'), findsOneWidget);
    expect(find.text('Add your first light'), findsOneWidget);
  });
}
