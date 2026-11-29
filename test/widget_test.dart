import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vedoro/main.dart';

void main() {
  setUpAll(() async {
    // Supabase Auth persists its session through shared_preferences.
    // Provide the in-memory implementation used by Flutter widget tests.
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'sb_publishable_test_key',
    );
  });

  testWidgets(
    'VEDORO authentication screen starts without a backend request',
    (WidgetTester tester) async {
      await tester.pumpWidget(const VedoroApp());
      await tester.pump();

      expect(find.text('VEDORO'), findsOneWidget);
      expect(find.text('البريد الإلكتروني'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
}
