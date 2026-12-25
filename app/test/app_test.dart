import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:futsal_booking_app/app.dart';

void main() {
  testWidgets('shows the sign-in screen when no session exists', (
    tester,
  ) async {
    await tester.pumpWidget(const FutsalBookingApp());

    expect(find.text('Book your next game'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('New here? Create an account'), findsOneWidget);
  });

  testWidgets('shows the desktop welcome layout without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const FutsalBookingApp());

    expect(find.text('Find your pitch.\nBring your people.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
