import 'package:salon_user/app/helper/locale_helper.dart';

double _spinnerAmount(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0;
}

int _spinnerInt(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  return int.tryParse(value.toString()) ?? 0;
}

int? _spinnerIntOrNull(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ??
      double.tryParse(value.toString())?.toInt();
}

DateTime? _spinnerDateOrNull(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString())?.toLocal();
}

List<int> _spinnerAmountList(dynamic raw) {
  if (raw is! List) return [1, 2, 3, 5, 8];
  final amounts = raw
      .map((e) => _spinnerInt(e))
      .where((e) => e > 0)
      .toList(growable: false);
  return amounts.isEmpty ? [1, 2, 3, 5, 8] : amounts;
}

/// Monthly Spin & Win credit info. Sent inside `data` by getStatus / spin /
/// redeem, and as the top-level `spin_credit` object by profile/getMyWallet
/// and profile/getMyWalletBalance. Credit is usable only in the calendar
/// month it was won; on the 1st it resets to 0.
class SpinCredit {
  final bool showPopup;
  final String? popupTitle;
  final String? popupMessage;
  final double usableAmount;
  final DateTime? expiresAt;
  final DateTime? resetsOn;
  final int? daysRemaining;
  final String? expiryMessage;

  const SpinCredit({
    this.showPopup = false,
    this.popupTitle,
    this.popupMessage,
    this.usableAmount = 0,
    this.expiresAt,
    this.resetsOn,
    this.daysRemaining,
    this.expiryMessage,
  });

  static String? _text(dynamic v) {
    final t = v?.toString().trim() ?? '';
    return t.isEmpty || t == 'null' ? null : t;
  }

  /// Null when [json] is not a map (for example `spin_credit: null`).
  static SpinCredit? fromJson(dynamic json) {
    if (json is! Map) return null;
    return SpinCredit(
      showPopup: json['show_popup'] == true,
      popupTitle: _text(json['popup_title']),
      popupMessage: _text(json['popup_message']),
      usableAmount: _spinnerAmount(json['usable_amount']),
      expiresAt: _spinnerDateOrNull(
          json['expires_at'] ?? json['expiry_date'] ?? json['valid_until']),
      resetsOn: _spinnerDateOrNull(json['resets_on']),
      daysRemaining: _spinnerIntOrNull(
          json['days_remaining'] ?? json['days_left'] ?? json['remaining_days']),
      expiryMessage: _text(json['expiry_message']),
    );
  }

  /// Days left in the month for this credit. 0 = last day (still usable),
  /// negative = expired. Null when there is no usable credit.
  int? get remainingDays {
    if (daysRemaining != null) return daysRemaining;
    if (expiresAt == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(expiresAt!.year, expiresAt!.month, expiresAt!.day);
    return end.difference(today).inDays;
  }
}

class SpinnerStatus {
  final bool hasAccess;
  final bool canSpin;
  final String? reason;
  final int spinsToday;
  final int spinsPerDay;
  final double pendingAmount;
  final double lifetimeEarned;
  final double lifetimeLimit;
  final double remainingCap;
  final List<int> wheelAmounts;
  final double minAmount;
  final double maxAmount;
  final double walletBalance;

  /// Optional validity info from the backend. Null when not sent.
  final int? validityDays;
  final int? daysRemaining;
  final DateTime? expiresAt;
  final String? expiryMessage;

  /// Monthly credit / popup fields from the same `data` map.
  final SpinCredit? credit;

  SpinnerStatus({
    required this.hasAccess,
    required this.canSpin,
    this.reason,
    required this.spinsToday,
    required this.spinsPerDay,
    required this.pendingAmount,
    required this.lifetimeEarned,
    required this.lifetimeLimit,
    required this.remainingCap,
    required this.wheelAmounts,
    required this.minAmount,
    required this.maxAmount,
    required this.walletBalance,
    this.validityDays,
    this.daysRemaining,
    this.expiresAt,
    this.expiryMessage,
    this.credit,
  });

  factory SpinnerStatus.fromJson(Map<String, dynamic> json) {
    return SpinnerStatus(
      hasAccess: json['has_access'] == true,
      canSpin: json['can_spin'] == true,
      reason: json['reason']?.toString(),
      spinsToday: _spinnerInt(json['spins_today']),
      spinsPerDay: _spinnerInt(json['spins_per_day']),
      pendingAmount: _spinnerAmount(json['pending_amount']),
      lifetimeEarned: _spinnerAmount(json['lifetime_earned']),
      lifetimeLimit: _spinnerAmount(json['lifetime_limit']),
      remainingCap: _spinnerAmount(json['remaining_cap']),
      wheelAmounts: _spinnerAmountList(json['wheel_amounts']),
      minAmount: _spinnerAmount(json['min_amount']),
      maxAmount: _spinnerAmount(json['max_amount']),
      walletBalance: _spinnerAmount(json['wallet_balance']),
      validityDays: _spinnerIntOrNull(json['validity_days']),
      daysRemaining: _spinnerIntOrNull(json['days_remaining'] ??
          json['days_left'] ??
          json['remaining_days']),
      expiresAt: _spinnerDateOrNull(
          json['expires_at'] ?? json['expiry_date'] ?? json['valid_until']),
      expiryMessage: (json['expiry_message']?.toString().trim().isEmpty ?? true)
          ? null
          : json['expiry_message'].toString().trim(),
      credit: SpinCredit.fromJson(json),
    );
  }

  /// Days left in the month for the credit: from `days_remaining`, or counted
  /// from `expires_at`. 0 = last day (still usable), negative = expired,
  /// null = no usable credit (backend sends null then).
  int? get remainingDays {
    if (daysRemaining != null) return daysRemaining;
    if (expiresAt == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(expiresAt!.year, expiresAt!.month, expiresAt!.day);
    return end.difference(today).inDays;
  }

  List<String> get wheelLabels => wheelAmounts
      .map((a) => AppCurrency.format(a, digits: 0))
      .toList(growable: false);
}

class SpinnerSpinResult {
  final int spinId;
  final double amount;
  final int segmentIndex;
  final List<int> wheelAmounts;
  final double pendingAmount;
  final double lifetimeEarned;
  final double remainingCap;
  final bool canSpin;
  final String? reason;

  SpinnerSpinResult({
    required this.spinId,
    required this.amount,
    required this.segmentIndex,
    required this.wheelAmounts,
    required this.pendingAmount,
    required this.lifetimeEarned,
    required this.remainingCap,
    required this.canSpin,
    this.reason,
  });

  factory SpinnerSpinResult.fromJson(Map<String, dynamic> json) {
    return SpinnerSpinResult(
      spinId: _spinnerInt(json['spin_id']),
      amount: _spinnerAmount(json['amount']),
      segmentIndex: _spinnerInt(json['segment_index']),
      wheelAmounts: _spinnerAmountList(json['wheel_amounts']),
      pendingAmount: _spinnerAmount(json['pending_amount']),
      lifetimeEarned: _spinnerAmount(json['lifetime_earned']),
      remainingCap: _spinnerAmount(json['remaining_cap']),
      canSpin: json['can_spin'] == true,
      reason: json['reason']?.toString(),
    );
  }
}

class SpinnerRedeemResult {
  final double redeemedAmount;
  final double pendingAmount;
  final double walletBalance;

  SpinnerRedeemResult({
    required this.redeemedAmount,
    required this.pendingAmount,
    required this.walletBalance,
  });

  factory SpinnerRedeemResult.fromJson(Map<String, dynamic> json) {
    return SpinnerRedeemResult(
      redeemedAmount: _spinnerAmount(json['redeemed_amount']),
      pendingAmount: _spinnerAmount(json['pending_amount']),
      walletBalance: _spinnerAmount(json['wallet_balance']),
    );
  }
}
