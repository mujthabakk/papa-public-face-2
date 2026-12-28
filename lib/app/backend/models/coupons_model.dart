import 'package:salon_user/app/helper/locale_helper.dart';

bool _truthy(dynamic value) {
  if (value == true) return true;
  final text = value?.toString().trim().toLowerCase();
  return text == '1' || text == 'true' || text == 'yes';
}

String? _offerString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  if (text.isEmpty || text == 'null' || text == 'undefined') return null;
  return text;
}

List<int> parseIdList(dynamic raw) {
  final ids = <int>[];
  if (raw is! List) return ids;
  for (final item in raw) {
    final id = item is int ? item : int.tryParse('$item') ?? 0;
    if (id > 0) ids.add(id);
  }
  return ids;
}

/// Ids from a list (`[1, 2]` or `[{id: 1}]`) or a comma string (`"1,2"`).
List<int> _offerIds(dynamic raw) {
  if (raw is String) {
    return raw
        .split(',')
        .map((e) => int.tryParse(e.trim()) ?? 0)
        .where((id) => id > 0)
        .toList();
  }
  if (raw is! List) return [];
  final ids = <int>[];
  for (final item in raw) {
    final value = item is Map ? (item['id'] ?? item['service_id']) : item;
    final id = int.tryParse('$value') ?? 0;
    if (id > 0) ids.add(id);
  }
  return ids;
}

class OfferPartnerModel {
  int? id;
  String? firstName;
  String? lastName;
  String? name;
  String? type;
  String? cover;
  String? image;
  String? address;
  String? lat;
  String? lng;

  /// Services this partner joined the campaign with. Empty when the
  /// backend doesn't send it.
  List<int> serviceIds;

  OfferPartnerModel({
    this.id,
    this.firstName,
    this.lastName,
    this.name,
    this.type,
    this.cover,
    this.image,
    this.address,
    this.lat,
    this.lng,
    this.serviceIds = const [],
  });

  factory OfferPartnerModel.fromJson(dynamic json) {
    final map =
        json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{};
    Map<String, dynamic> location = {};
    if (map['location'] is Map) {
      location = Map<String, dynamic>.from(map['location']);
    }
    return OfferPartnerModel(
      id: int.tryParse(map['id']?.toString() ?? ''),
      firstName: _offerString(map['first_name']),
      lastName: _offerString(map['last_name']),
      name: _offerString(map['name']),
      type: _offerString(map['type']),
      cover: _offerString(map['cover']) ?? _offerString(map['image']),
      image: _offerString(map['image']) ?? _offerString(map['cover']),
      address:
          _offerString(map['address']) ?? _offerString(location['address']),
      lat: _offerString(map['lat']) ??
          _offerString(location['lat']) ??
          _offerString(location['latitude']),
      lng: _offerString(map['lng']) ??
          _offerString(location['lng']) ??
          _offerString(location['longitude']),
      serviceIds: _offerIds(map['service_ids'] ?? map['services']),
    );
  }

  String get displayName {
    if ((name ?? '').isNotEmpty) return name!;
    return '${firstName ?? ''} ${lastName ?? ''}'.trim();
  }

  String get coverPath => cover ?? image ?? '';
}

class OfferServiceModel {
  int? id;
  int? serviceId;
  String? name;
  String? cover;
  String? image;
  double? price;
  double? amount;
  double? originalPrice;
  double? offerPrice;
  double? duration;
  double? discount;
  int? type;
  int? status;

  OfferServiceModel({
    this.id,
    this.serviceId,
    this.name,
    this.cover,
    this.image,
    this.price,
    this.amount,
    this.originalPrice,
    this.offerPrice,
    this.duration,
    this.discount,
    this.type,
    this.status,
  });

  factory OfferServiceModel.fromJson(dynamic json) {
    final map =
        json is Map ? Map<String, dynamic>.from(json) : <String, dynamic>{};
    final original = double.tryParse(map['original_price']?.toString() ?? '') ??
        double.tryParse(map['price']?.toString() ?? '');
    final offer = double.tryParse(map['offer_price']?.toString() ?? '') ??
        double.tryParse(map['amount']?.toString() ?? '');
    return OfferServiceModel(
      id: int.tryParse(map['id']?.toString() ?? ''),
      serviceId: int.tryParse(map['service_id']?.toString() ?? ''),
      name: _offerString(map['name']),
      cover: _offerString(map['cover']) ?? _offerString(map['image']),
      image: _offerString(map['image']) ?? _offerString(map['cover']),
      originalPrice: original,
      offerPrice: offer,
      price: original ?? double.tryParse(map['price']?.toString() ?? ''),
      amount: offer ?? double.tryParse(map['amount']?.toString() ?? ''),
      duration: double.tryParse(map['duration']?.toString() ?? ''),
      discount: double.tryParse(map['discount']?.toString() ?? ''),
      type: int.tryParse(map['type']?.toString() ?? ''),
      status: int.tryParse(map['status']?.toString() ?? ''),
    );
  }

  String get coverPath => cover ?? image ?? '';
}

class CouponsModel {
  int? id;
  String? name;
  String? shortDescriptions;
  String? code;
  int? type;
  int? forWhome;
  double? discount;
  double? upto;
  String? startDate;
  String? expire;
  String? freelancerIds;
  String? partnerIds;
  String? serviceIds;
  String? couponScope;
  int? maxUsage;
  double? minCartValue;
  int? validations;
  int? userLimitValidation;
  String? extraField;
  String? image;
  String? cover;
  int? status;
  bool? maxUsageExceeded;
  bool firstTimeUserOnly = false;
  bool alreadyUsed = false;
  bool canApply = true;
  String? deniedReason;
  bool showPopup = false;
  String? popupTitle;
  String? popupMessage;
  List<OfferPartnerModel> partners = [];
  List<OfferServiceModel> services = [];
  OfferPartnerModel? partner;

  CouponsModel({
    this.id,
    this.name,
    this.shortDescriptions,
    this.code,
    this.type,
    this.forWhome,
    this.discount,
    this.upto,
    this.startDate,
    this.expire,
    this.freelancerIds,
    this.partnerIds,
    this.serviceIds,
    this.couponScope,
    this.maxUsage,
    this.minCartValue,
    this.validations,
    this.userLimitValidation,
    this.extraField,
    this.image,
    this.cover,
    this.status,
    this.maxUsageExceeded,
    this.firstTimeUserOnly = false,
    this.alreadyUsed = false,
    this.canApply = true,
    this.deniedReason,
    this.showPopup = false,
    this.popupTitle,
    this.popupMessage,
    List<OfferPartnerModel>? partners,
    List<OfferServiceModel>? services,
    this.partner,
  }) {
    this.partners = partners ?? [];
    this.services = services ?? [];
  }

  static CouponsModel? tryParse(dynamic json) {
    try {
      if (json is! Map) return null;
      final model = CouponsModel.fromJson(Map<String, dynamic>.from(json));
      if ((model.id ?? 0) <= 0 &&
          (model.code ?? '').isEmpty &&
          (model.name ?? '').isEmpty) {
        return null;
      }
      return model;
    } catch (_) {
      return null;
    }
  }

  CouponsModel.fromJson(Map<String, dynamic> json) {
    id = int.tryParse(json['id']?.toString() ?? '') ?? 0;
    name = _offerString(json['name']);
    shortDescriptions = _offerString(json['short_descriptions']);
    code = _offerString(json['code']) ??
        _offerString(json['coupon_code']) ??
        _offerString(json['offer_code']);
    type = int.tryParse(json['type']?.toString() ?? '') ?? 1;
    forWhome = int.tryParse(json['for']?.toString() ?? '');
    discount = double.tryParse(json['discount']?.toString() ?? '') ??
        double.tryParse(json['off']?.toString() ?? '') ??
        double.tryParse(json['percent']?.toString() ?? '') ??
        double.tryParse(json['percentage']?.toString() ?? '') ??
        0;
    if ((discount ?? 0) <= 0) {
      final blob =
          '${json['name'] ?? ''} ${json['short_descriptions'] ?? ''} ${json['description'] ?? ''}';
      final match = RegExp(r'(\d+(?:\.\d+)?)\s*%').firstMatch(blob);
      if (match != null) {
        discount = double.tryParse(match.group(1) ?? '') ?? 0;
        type = 1;
      }
    }
    upto = double.tryParse(json['upto']?.toString() ?? '') ?? 0;
    startDate = _offerString(json['start_date']);
    expire = _offerString(json['expire']);
    freelancerIds = _offerString(json['freelancer_ids']) ??
        _offerString(json['partner_ids']);
    partnerIds = _offerString(json['partner_ids']);
    serviceIds = _offerString(json['service_ids']);
    couponScope = _offerString(json['coupon_scope']);
    maxUsage = int.tryParse(json['max_usage']?.toString() ?? '') ?? 0;
    minCartValue =
        double.tryParse(json['min_cart_value']?.toString() ?? '') ?? 0;
    validations = int.tryParse(json['validations']?.toString() ?? '') ?? 0;
    userLimitValidation =
        int.tryParse(json['user_limit_validation']?.toString() ?? '') ?? 0;
    extraField = _offerString(json['extra_field']);
    image = _offerString(json['image']) ?? _offerString(json['cover']);
    cover = _offerString(json['cover']) ?? _offerString(json['image']);
    status = int.tryParse(json['status']?.toString() ?? '') ?? 1;
    maxUsageExceeded = json['max_usage_exceeded'] == true ||
        json['max_usage_exceeded']?.toString() == '1';
    firstTimeUserOnly = _truthy(json['first_time_user']) ||
        _truthy(json['first_user_only']) ||
        _truthy(json['firstTimeUserOnly']) ||
        _truthy(json['is_first_user']) ||
        _truthy(json['for_first_user']);
    alreadyUsed = _truthy(json['already_used']) || _truthy(json['used']);
    if (json.containsKey('can_apply')) {
      canApply = _truthy(json['can_apply']);
    } else {
      canApply = !alreadyUsed;
    }
    deniedReason = _offerString(json['denied_reason']);
    showPopup = _truthy(json['show_popup']);
    popupTitle = _offerString(json['popup_title']);
    popupMessage = _offerString(json['popup_message']);

    try {
      final rawPartners = json['partners'];
      if (rawPartners is List) {
        partners = rawPartners
            .map((e) => OfferPartnerModel.fromJson(e))
            .where((p) => (p.id ?? 0) > 0)
            .toList();
      } else if (rawPartners is Map) {
        final parsed = OfferPartnerModel.fromJson(rawPartners);
        if ((parsed.id ?? 0) > 0) partners = [parsed];
      }
    } catch (_) {}

    try {
      if (json['partner'] is Map) {
        partner = OfferPartnerModel.fromJson(json['partner']);
        if (partners.isEmpty && (partner?.id ?? 0) > 0) {
          partners = [partner!];
        }
      }
    } catch (_) {}

    try {
      final rawServices = json['services'];
      if (rawServices is List) {
        services = rawServices
            .map((e) => OfferServiceModel.fromJson(e))
            .where((s) => (s.name ?? '').isNotEmpty)
            .toList();
      } else if (rawServices is Map) {
        final parsed = OfferServiceModel.fromJson(rawServices);
        if ((parsed.name ?? '').isNotEmpty) services = [parsed];
      }
    } catch (_) {}
  }

  bool get isFirstTimeUserOffer {
    if (firstTimeUserOnly) return true;
    return looksLikeFirstUserOffer(name: name, code: code);
  }

  void applyEligibilityFrom(CouponsModel other) {
    canApply = other.canApply;
    alreadyUsed = other.alreadyUsed;
    showPopup = other.showPopup;
    popupTitle = other.popupTitle ?? popupTitle;
    popupMessage = other.popupMessage ?? popupMessage;
    deniedReason = other.deniedReason ?? deniedReason;
    firstTimeUserOnly = firstTimeUserOnly || other.firstTimeUserOnly;
  }

  static bool looksLikeFirstUserOffer({String? name, String? code}) {
    final hay = '${name ?? ''} ${code ?? ''}'.toLowerCase();
    final compact = hay.replaceAll(RegExp(r'[\s_-]+'), '');
    return hay.contains('first user') ||
        hay.contains('first-user') ||
        hay.contains('first_user') ||
        compact.contains('firstuser') ||
        compact.contains('fristuser') ||
        hay.contains('new user') ||
        hay.contains('new-user') ||
        hay.contains('new_user') ||
        compact.contains('newuser');
  }

  static bool matchesCode(CouponsModel coupon, String lookup) {
    final needle = lookup.trim().toLowerCase();
    if (needle.isEmpty) return false;
    final couponCode = (coupon.code ?? '').trim().toLowerCase();
    final couponName = (coupon.name ?? '').trim().toLowerCase();
    return couponCode == needle || couponName == needle;
  }

  bool get isPublicScope =>
      (couponScope ?? '').toLowerCase() == 'public' ||
      (partnerIds ?? '').toUpperCase() == 'ALL';

  bool get hasPartners =>
      partners.isNotEmpty ||
      (partner?.id ?? 0) > 0 ||
      ((partnerIds ?? '').isNotEmpty &&
          (partnerIds ?? '').toUpperCase() != 'ALL');

  bool get hasServices =>
      services.isNotEmpty ||
      ((serviceIds ?? '').isNotEmpty &&
          (serviceIds ?? '').toLowerCase() != 'null');

  bool get canBook => hasPartners && hasServices;

  /// Offer image from GET (`image` and `cover` are the same URL).
  String get coverPath => image ?? cover ?? '';

  List<int> get bookableServiceIds {
    final listingIds = <int>{};
    final catalogIds = <int>{};
    for (final service in services) {
      if ((service.id ?? 0) > 0) listingIds.add(service.id!);
      if ((service.serviceId ?? 0) > 0) catalogIds.add(service.serviceId!);
    }
    for (final raw in (serviceIds ?? '').split(',')) {
      final id = int.tryParse(raw.trim()) ?? 0;
      if (id > 0) listingIds.add(id);
    }
    if (listingIds.isNotEmpty) return listingIds.toList();
    return catalogIds.toList();
  }

  String get discountLabel {
    final value = discount ?? 0;
    final pretty = value.truncateToDouble() == value
        ? value.toStringAsFixed(0)
        : value.toString();
    if ((type ?? 1) == 1) return '$pretty% OFF';
    return '${AppCurrency.format(value)} OFF';
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['name'] = name;
    data['short_descriptions'] = shortDescriptions;
    data['code'] = code;
    data['type'] = type;
    data['for'] = forWhome;
    data['discount'] = discount;
    data['upto'] = upto;
    data['start_date'] = startDate;
    data['expire'] = expire;
    data['freelancer_ids'] = freelancerIds;
    data['partner_ids'] = partnerIds;
    data['service_ids'] = serviceIds;
    data['coupon_scope'] = couponScope;
    data['max_usage'] = maxUsage;
    data['min_cart_value'] = minCartValue;
    data['validations'] = validations;
    data['user_limit_validation'] = userLimitValidation;
    data['extra_field'] = extraField;
    data['image'] = image;
    data['cover'] = cover;
    data['status'] = status;
    data['max_usage_exceeded'] = maxUsageExceeded;
    data['first_time_user'] = firstTimeUserOnly;
    return data;
  }
}
