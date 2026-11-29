import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vedoro/main.dart';

void main() {
  setUpAll(() async {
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
      expect(find.text('البريد الإلكتروني'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
