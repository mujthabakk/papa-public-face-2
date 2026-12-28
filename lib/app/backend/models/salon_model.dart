import 'package:salon_user/app/backend/models/timing_model.dart';
import 'package:salon_user/app/util/open_hours.dart';

/// All groups a partner serves (0 Kid, 1 Male, 2 Female, 3 Family), from
/// `genders` (list), else `gender_csv` ("0,2"), else the single `gender`.
List<int> parseGenders(Map<String, dynamic> json, int? single) {
  final out = <int>[];
  void add(dynamic v) {
    final g = int.tryParse('$v'.trim());
    if (g != null && g >= 0 && g <= 3 && !out.contains(g)) out.add(g);
  }

  final raw = json['genders'];
  if (raw is List) {
    raw.forEach(add);
  } else if (raw is String) {
    raw.split(',').forEach(add);
  }
  if (out.isEmpty && json['gender_csv'] != null) {
    json['gender_csv'].toString().split(',').forEach(add);
  }
  if (out.isEmpty && single != null) add(single);
  return out;
}

class SalonModel {
  int? serviceId;
  String? serviceName;
  int? id;
  int? uid;
  String? name;
  double? rating;
  int? totalRating;
  String? address;
  String? cover;
  double? salonLat;
  double? salonLng;
  bool? isPremium;
  double? distance;
  int? gender;
  List<int> genders = [];
  int? status;
  int? duration;
  double? price;
  double? off;
  double? discount;
  //List<int>? categories; // For parsing "categories"
  int? reviewCount;
  List<TimingModel>? timing;
  bool? isOpenFlag;
  bool hoursResolved = false;

  SalonModel({
    this.serviceId,
    this.serviceName,
    this.id,
    this.uid,
    this.status,
    this.name,
    this.rating,
    this.totalRating,
    this.isPremium,
    this.address,
    this.cover,
    this.salonLat,
    this.salonLng,
    this.distance,
    this.gender,
    this.duration,
    this.price,
    this.off,
    this.discount,
    // this.categories,
    this.reviewCount,
    this.timing,
    this.isOpenFlag,
    this.hoursResolved = false,
  });

  // Parsing JSON data with null checks and default values
  SalonModel.fromJson(Map<String, dynamic> json) {
    serviceId = int.tryParse(json['service_id']?.toString() ?? '') ?? 0;
    serviceName = json['service_name']?.toString() ?? 'Unknown Service';
    id = int.tryParse(json['id']?.toString() ?? '') ?? 0;
    uid = int.tryParse(json['uid']?.toString() ?? '') ?? 0;
    name = json['name']?.toString() ?? 'Unknown Name';
    status = int.tryParse(json['status']?.toString() ?? '') ?? 1;
    isPremium =
        json['is_premium'] == true || json['is_premium']?.toString() == '1';
    rating = double.tryParse(json['rating']?.toString() ?? '') ?? 0.0;
    totalRating = int.tryParse(json['total_rating']?.toString() ?? '') ?? 0;
    address = json['address']?.toString() ?? 'Unknown Address';
    cover = json['cover']?.toString() ?? '';
    salonLat =
        double.tryParse((json['salon_lat'] ?? json['lat'])?.toString() ?? '') ??
            0.0;
    salonLng =
        double.tryParse((json['salon_lng'] ?? json['lng'])?.toString() ?? '') ??
            0.0;
    distance = double.tryParse(json['distance']?.toString() ?? '') ?? 0.0;
    gender = int.tryParse(json['gender']?.toString() ?? '');
    genders = parseGenders(json, gender);
    duration = int.tryParse(json['duration']?.toString() ?? '');
    price = double.tryParse(json['price']?.toString() ?? '') ?? 0.0;
    off = double.tryParse(json['off']?.toString() ?? '') ?? 0.0;
    discount = double.tryParse(json['discount']?.toString() ?? '') ?? 0.0;
    // categories = json['categories'] != null
    //     ? (json['categories'] as String)
    //         .replaceAll(RegExp(r'[\[\]]'), '') // Remove brackets
    //         .split(',')
    //         .map((e) => int.tryParse(e) ?? 0)
    //         .toList()
    //     : <int>[]; // Empty list if no categories
    reviewCount = int.tryParse(json['review_count']?.toString() ?? '') ?? 0;
    timing = OpenHours.parse(json['timing']);
    hoursResolved = timing != null && timing!.isNotEmpty;
    if (json['is_open'] != null || json['open_now'] != null) {
      final raw = json['is_open'] ?? json['open_now'];
      isOpenFlag = raw == true || raw?.toString() == '1';
      hoursResolved = true;
    }
  }

  bool get isOpenNow {
    if (timing != null && timing!.isNotEmpty) {
      return OpenHours.isOpen(timing);
    }
    return isOpenFlag == true;
  }

  // Serializing to JSON
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['service_id'] = serviceId;
    data['service_name'] = serviceName;
    data['id'] = id;
    data['uid'] = uid;
    data['name'] = name;
    data['rating'] = rating;
    data['is_premium'] = isPremium;
    data['total_rating'] = totalRating;
    data['status'] = status;
    data['address'] = address;
    data['cover'] = cover;
    data['salon_lat'] = salonLat;
    data['salon_lng'] = salonLng;
    data['distance'] = distance;
    data['gender'] = gender;
    data['genders'] = genders;
    data['duration'] = duration;
    data['price'] = price;
    data['off'] = off;
    data['discount'] = discount;
    //data['categories'] = categories;
    data['review_count'] = reviewCount;
    return data;
  }
}
