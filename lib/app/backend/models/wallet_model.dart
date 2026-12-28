class WalletModel {
  String? amount;
  String? uuid;
  String? type;
  String? note;
  String? createdAt;
  String? updatedAt;

  // New getMyWallet fields (null on old backend responses).
  String? title; // "Spin & Win redeemed"
  String? label; // REDEEMED, POINTS, REFUND, REWARD, USED, EXPIRED
  String? subtitle; // validity, shop name or expiry reason
  String? direction; // credit / debit
  double? displayAmount; // always positive
  String? status; // active, received, used, expired
  String? statusLabel; // "Active"
  String? expiresAt;
  String? usedForType; // booking / order
  int? usedForId;
  String? usedForName;

  WalletModel(
      {this.amount,
      this.uuid,
      this.type,
      this.note,
      this.createdAt,
      this.updatedAt});

  bool get isCashback {
    final blob = '${type ?? ''} ${note ?? ''}'.toLowerCase();
    return blob.contains('cashback');
  }

  bool get isAffiliate {
    final blob = '${type ?? ''} ${note ?? ''}'.toLowerCase();
    return blob.contains('affiliate');
  }

  bool get isCredit {
    if (direction != null) return direction == 'credit';
    final blob = '${type ?? ''} ${note ?? ''}'.toLowerCase();
    return isCashback ||
        blob.contains('credit') ||
        blob.contains('add') ||
        blob.contains('deposit');
  }

  WalletModel.fromJson(Map<String, dynamic> json) {
    amount = json['amount']?.toString();
    uuid = json['uuid']?.toString();
    type = json['type']?.toString();
    final meta = json['meta'];
    final metaNote = meta is Map
        ? (meta['description'] ?? meta['note'] ?? meta['message'] ?? meta['title'])
            ?.toString()
        : null;
    note = (json['note'] ??
            json['notes'] ??
            json['message'] ??
            json['description'] ??
            json['remark'] ??
            json['title'] ??
            metaNote)
        ?.toString();
    createdAt = json['created_at']?.toString();
    updatedAt = json['updated_at']?.toString();

    String? txt(dynamic v) {
      final t = v?.toString().trim() ?? '';
      return t.isEmpty || t == 'null' ? null : t;
    }

    title = txt(json['title']);
    label = txt(json['label']);
    subtitle = txt(json['subtitle']);
    direction = txt(json['direction'])?.toLowerCase();
    displayAmount = json['display_amount'] == null
        ? null
        : double.tryParse(json['display_amount'].toString());
    status = txt(json['status'])?.toLowerCase();
    statusLabel = txt(json['status_label']);
    expiresAt = txt(json['expires_at']);
    final used = json['used_for'];
    if (used is Map) {
      usedForType = txt(used['type']);
      usedForId = int.tryParse(used['id']?.toString() ?? '');
      usedForName = txt(used['name']);
    }
  }

  /// New format: server sends title / direction / display_amount.
  bool get hasNewFormat => title != null || displayAmount != null;

  /// Line under the title: subtitle, else what it was used for.
  String? get detailLine {
    if (subtitle != null) return subtitle;
    if (usedForType == null) return null;
    final kind = usedForType == 'order' ? 'Order' : 'Booking';
    final id = usedForId == null ? '' : ' #$usedForId';
    return usedForName == null ? '$kind$id' : '$kind$id · $usedForName';
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['amount'] = amount;
    data['uuid'] = uuid;
    data['type'] = type;
    data['created_at'] = createdAt;
    data['updated_at'] = updatedAt;
    return data;
  }
}
