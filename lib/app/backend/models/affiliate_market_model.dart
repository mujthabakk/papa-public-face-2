class AffiliateProduct {
  final int id;
  final String name;
  final String cover;
  final double sellPrice;
  final double percent;
  final String start;
  final String end;
  final bool joined;
  final bool canJoin;
  final String couponCode;
  final String joinLabel;

  const AffiliateProduct({
    required this.id,
    required this.name,
    required this.cover,
    required this.sellPrice,
    required this.percent,
    required this.start,
    required this.end,
    required this.joined,
    required this.canJoin,
    required this.couponCode,
    required this.joinLabel,
  });

  factory AffiliateProduct.fromJson(Map<String, dynamic> json) {
    bool on(dynamic value) =>
        value == true || value == 1 || value?.toString() == '1';
    final product = json['product'] is Map
        ? Map<String, dynamic>.from(json['product'] as Map)
        : <String, dynamic>{};
    final id = int.tryParse(
            '${json['product_id'] ?? product['id'] ?? json['id'] ?? 0}') ??
        0;
    return AffiliateProduct(
      id: id,
      name: (json['name'] ?? json['product_name'] ?? product['name'] ?? '')
          .toString(),
      cover: (json['cover'] ?? json['image'] ?? '').toString(),
      sellPrice: double.tryParse('${json['sell_price'] ?? json['customer_pays'] ?? 0}') ?? 0,
      percent: double.tryParse(
              '${json['affiliate_percent'] ?? json['commission_percent'] ?? json['percent'] ?? 0}') ??
          0,
      start: (json['affiliate_start'] ?? json['start'] ?? '').toString(),
      end: (json['affiliate_end'] ?? json['end'] ?? '').toString(),
      joined: on(json['joined'] ?? json['already_joined']),
      canJoin: json.containsKey('can_join') ? on(json['can_join']) : true,
      couponCode: (json['coupon_code'] ?? json['code'] ?? '').toString(),
      joinLabel: (json['join_label'] ?? '').toString(),
    );
  }

  AffiliateProduct copyWith({
    bool? joined,
    bool? canJoin,
    String? couponCode,
    String? joinLabel,
    double? percent,
  }) {
    return AffiliateProduct(
      id: id,
      name: name,
      cover: cover,
      sellPrice: sellPrice,
      percent: percent ?? this.percent,
      start: start,
      end: end,
      joined: joined ?? this.joined,
      canJoin: canJoin ?? this.canJoin,
      couponCode: couponCode ?? this.couponCode,
      joinLabel: joinLabel ?? this.joinLabel,
    );
  }
}

class AffiliateSale {
  final String title;
  final String code;
  final double amount;
  final String when;

  const AffiliateSale({
    required this.title,
    required this.code,
    required this.amount,
    required this.when,
  });

  factory AffiliateSale.fromJson(Map<String, dynamic> json) {
    final product = (json['product_name'] ?? json['product'] ?? json['name'] ?? '')
        .toString();
    final orderId = (json['order_id'] ?? json['id'] ?? '').toString();
    return AffiliateSale(
      title: product.isNotEmpty
          ? product
          : (orderId.isEmpty ? 'Order' : 'Order #$orderId'),
      code: (json['coupon_code'] ?? json['code'] ?? '').toString(),
      amount: double.tryParse(
              '${json['commission'] ?? json['credited_amount'] ?? json['amount'] ?? json['total_commission'] ?? 0}') ??
          0,
      when: (json['created_at'] ?? json['date'] ?? json['credited_at'] ?? '')
          .toString(),
    );
  }
}

class AffiliateSummary {
  final double creditedAmount;
  final double totalCommission;
  final double walletBalance;
  final List<AffiliateProduct> joined;
  final List<AffiliateSale> sales;

  const AffiliateSummary({
    required this.creditedAmount,
    required this.totalCommission,
    required this.walletBalance,
    required this.joined,
    required this.sales,
  });

  factory AffiliateSummary.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    List<AffiliateProduct> products(dynamic raw) {
      if (raw is! List) return [];
      return raw
          .whereType<Map>()
          .map((row) => AffiliateProduct.fromJson(Map<String, dynamic>.from(row)))
          .where((row) => row.id > 0 || row.name.isNotEmpty)
          .toList();
    }

    List<AffiliateSale> salesOf(dynamic raw) {
      if (raw is! List) return [];
      return raw
          .whereType<Map>()
          .map((row) => AffiliateSale.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    }

    return AffiliateSummary(
      creditedAmount: double.tryParse('${data['credited_amount'] ?? 0}') ?? 0,
      totalCommission:
          double.tryParse('${data['total_commission'] ?? 0}') ?? 0,
      walletBalance: double.tryParse('${data['wallet_balance'] ?? 0}') ?? 0,
      joined: products(data['joined']),
      sales: salesOf(data['commission_details'] ?? data['sales']),
    );
  }
}

class AffiliateJoinResult {
  final bool ok;
  final bool alreadyJoined;
  final String code;
  final double percent;
  final String message;

  const AffiliateJoinResult({
    required this.ok,
    required this.alreadyJoined,
    required this.code,
    required this.percent,
    required this.message,
  });
}

class AffiliateCouponResult {
  final bool ok;
  final String code;
  final String message;

  const AffiliateCouponResult({
    required this.ok,
    required this.code,
    required this.message,
  });
}
