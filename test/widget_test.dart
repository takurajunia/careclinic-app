import 'package:flutter_test/flutter_test.dart';

import 'package:careclinic_app/main.dart';

void main() {
  testWidgets('shows the sign-in screen when signed out', (tester) async {
    await tester.pumpWidget(const CareclinicApp());

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
  });
}
