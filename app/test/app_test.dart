import 'package:bidkaro/data/api.dart';
import 'package:bidkaro/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

void main() {
  late FakeApi api;
  setUp(() => api = FakeApi());

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(BidKaroApp(api: api));
    await tester.pump();
    await tester.pump();
  }

  Future<void> openItem(WidgetTester tester) async {
    await start(tester);
    await tester.tap(find.text('Old camera'));
    await tester.pumpAndSettle();
  }

  Future<void> logIn(WidgetTester tester) async {
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'ravi@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'password',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
  }

  testWidgets('a failed first load can be retried', (tester) async {
    api.error = const ApiException('No connection');
    await start(tester);
    expect(find.text('No connection'), findsOneWidget);
    api.error = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Old camera'), findsOneWidget);
  });

  testWidgets('bidding asks for login first, then shows who leads', (
    tester,
  ) async {
    await openItem(tester);
    await tester.tap(find.text('Place bid'));
    await tester.pumpAndSettle();
    expect(api.bidsSent, isEmpty);
    await logIn(tester);
    expect(api.bidsSent, [1000]);
    expect(find.text('You have the highest bid'), findsWidgets);
    expect(find.text('Place bid'), findsNothing);
  });

  testWidgets('a bid below the minimum is stopped in the app', (tester) async {
    await openItem(tester);
    await tester.enterText(find.byType(TextField), '999');
    await tester.tap(find.text('Place bid'));
    await tester.pump();
    expect(find.text('Bid at least ₹1,000'), findsOneWidget);
    expect(api.bidsSent, isEmpty);
  });

  testWidgets('another person\'s bid appears by itself', (tester) async {
    await openItem(tester);
    api.streams.single.add(sampleItem(price: 4000, bids: 1, leader: 3));
    await tester.pumpAndSettle();
    expect(find.text('₹4,000'), findsOneWidget);
    expect(find.text('At least ₹4,100'), findsOneWidget);
  });

  testWidgets('a finished auction cannot be bid on', (tester) async {
    api.current = sampleItem(price: 4000, bids: 1, leader: 3, ended: true);
    await openItem(tester);
    expect(find.text('Sold to Person 3'), findsOneWidget);
    expect(find.text('Place bid'), findsNothing);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    api.list = [
      sampleItem(title: 'A long name for an old film camera', price: 9999999),
    ];
    api.current = sampleItem(price: 9999999, bids: 12, leader: 3);
    await start(tester);
    await tester.tap(find.textContaining('A long name'));
    await tester.pumpAndSettle();
    expect(find.text('Place bid'), findsOneWidget);
  });
}
