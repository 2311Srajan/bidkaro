/// One item for sale, as the API sends it. Prices are whole rupees.
class Item {
  const Item({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.sellerId,
    required this.sellerName,
    required this.startPrice,
    required this.currentPrice,
    required this.nextBid,
    required this.bidCount,
    required this.highestBidderId,
    required this.highestBidderName,
    required this.endsAt,
    required this.ended,
    this.bids = const [],
  });

  factory Item.fromJson(Map<String, dynamic> json) => Item(
    id: json['id'] as int,
    title: json['title'] as String,
    description: json['description'] as String,
    category: json['category'] as String,
    sellerId: json['sellerId'] as int,
    sellerName: json['sellerName'] as String,
    startPrice: json['startPrice'] as int,
    currentPrice: json['currentPrice'] as int?,
    nextBid: json['nextBid'] as int,
    bidCount: json['bidCount'] as int,
    highestBidderId: json['highestBidderId'] as int?,
    highestBidderName: json['highestBidderName'] as String?,
    endsAt: DateTime.parse(json['endsAt'] as String),
    ended: json['ended'] as bool,
    bids: [
      for (final bid in json['bids'] as List<dynamic>? ?? const [])
        Bid.fromJson(bid as Map<String, dynamic>),
    ],
  );

  final int id;
  final String title;
  final String description;
  final String category;
  final int sellerId;
  final String sellerName;
  final int startPrice;

  /// Null until someone bids.
  final int? currentPrice;

  /// The lowest amount the server will accept now.
  final int nextBid;
  final int bidCount;
  final int? highestBidderId;
  final String? highestBidderName;
  final DateTime endsAt;
  final bool ended;

  /// Filled only when one item is opened, highest first.
  final List<Bid> bids;

  int get price => currentPrice ?? startPrice;
}

class Bid {
  const Bid({required this.amount, required this.bidderName});

  factory Bid.fromJson(Map<String, dynamic> json) => Bid(
    amount: json['amount'] as int,
    bidderName: json['bidderName'] as String,
  );

  final int amount;
  final String bidderName;
}

enum Standing { leading, outbid, won, lost }

/// An item the user has bid on, and where they stand.
class MyBid {
  const MyBid({
    required this.item,
    required this.amount,
    required this.standing,
  });

  factory MyBid.fromJson(Map<String, dynamic> json) => MyBid(
    item: Item.fromJson(json),
    amount: json['myBid'] as int,
    standing: Standing.values.byName(json['standing'] as String),
  );

  final Item item;
  final int amount;
  final Standing standing;
}

class User {
  const User({required this.id, required this.name});
  final int id;
  final String name;
}

/// 150000 -> ₹1,50,000 (Indian digit grouping).
String rupees(int amount) {
  final digits = '$amount';
  if (digits.length <= 3) return '₹$digits';
  final last = digits.substring(digits.length - 3);
  final rest = digits
      .substring(0, digits.length - 3)
      .replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},');
  return '₹$rest,$last';
}

/// 1d 4h, 3h 20m, 4m 05s, or Ended.
String timeLeft(Duration left) {
  if (left <= Duration.zero) return 'Ended';
  if (left.inDays > 0) return '${left.inDays}d ${left.inHours % 24}h';
  if (left.inHours > 0) return '${left.inHours}h ${left.inMinutes % 60}m';
  return '${left.inMinutes}m ${'${left.inSeconds % 60}'.padLeft(2, '0')}s';
}
