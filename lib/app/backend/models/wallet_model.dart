class WalletModel {
  String? amount;
  String? uuid;
  String? type;
  String? note;
  String? createdAt;
  String? updatedAt;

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
