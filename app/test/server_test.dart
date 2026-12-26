@Tags(['server'])
library;

import 'package:bidkaro/data/api.dart';
import 'package:bidkaro/data/item.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs the app's own API code against the real Node.js server and PostgreSQL:
/// flutter test --run-skipped -t server --dart-define=API_URL=http://localhost:3000
void main() {
  test('two people bid on a new item and see each other live', () async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    Future<Api> person(String name) async {
      final api = Api();
      await api.register(name, '$name$stamp@example.com', 'password-1');
      return api;
    }

    final seller = await person('asha');
    final ravi = await person('ravi');
    final meera = await person('meera');

    final listed = await seller.sell(
      title: 'Test camera $stamp',
      description: 'Works',
      category: 'Cameras',
      startPrice: 1000,
      minStep: 100,
      durationHours: 1,
    );
    expect(await ravi.items(search: '$stamp'), hasLength(1));

    final seen = <int>[];
    final live = ravi.watch(listed.id).listen((i) => seen.add(i.price));
    await Future<void>.delayed(const Duration(milliseconds: 500));

    await ravi.placeBid(listed.id, 1000);
    await expectLater(
      meera.placeBid(listed.id, 1050),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'BID_TOO_LOW')),
    );
    await meera.placeBid(listed.id, 1100);
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(seen, [1000, 1100]);
    expect((await ravi.myBids()).single.standing, Standing.outbid);
    expect((await meera.myBids()).single.standing, Standing.leading);
    await live.cancel();
  }, skip: 'needs a running server');
}
