import 'package:get/get.dart';
import 'package:salon_user/app/backend/api/api.dart';
import 'package:salon_user/app/backend/api/api_response.dart';
import 'package:salon_user/app/backend/models/affiliate_market_model.dart';
import 'package:salon_user/app/helper/shared_pref.dart';
import 'package:salon_user/app/util/constant.dart';

class AffiliateParser {
  final SharedPreferencesManager sharedPreferencesManager;
  final ApiService apiService;

  AffiliateParser({
    required this.apiService,
    required this.sharedPreferencesManager,
  });

  bool isLoggedIn() {
    final uid = sharedPreferencesManager.getString('uid');
    return uid != null && uid.isNotEmpty;
  }

  Future<({List<AffiliateProduct> products, bool loginRequired, String message})>
      market() async {
    final response = await apiService.postPublic(
      AppConstants.productGetAffiliateMarket,
      {},
    );
    final map = ApiBody.asMap(response.body) ?? {};
    final message = (map['message'] ?? '').toString().trim();
    final loginRequired = map['login_required'] == true ||
        map['login_required']?.toString() == '1';
    if (loginRequired || response.statusCode == 401) {
      return (products: <AffiliateProduct>[], loginRequired: true, message: message);
    }
    final products = ApiBody.asList(map, keys: const [
      'data',
      'products',
      'items',
      'result',
      'list',
    ]).whereType<Map>().map((row) {
      return AffiliateProduct.fromJson(Map<String, dynamic>.from(row));
    }).where((row) => row.id > 0 || row.name.isNotEmpty).toList();
    return (products: products, loginRequired: false, message: message);
  }

  Future<AffiliateSummary> mine() async {
    Response? last;
    for (final path in [
      AppConstants.productMyAffiliate,
      AppConstants.productGetAffiliate,
    ]) {
      last = await apiService.postPublic(path, {});
      if (last.statusCode == 200) break;
    }
    final map = ApiBody.asMap(last?.body) ?? {};
    return AffiliateSummary.fromJson(map);
  }

  Future<AffiliateJoinResult> join(int productId) async {
    final response = await apiService.postPublic(
      AppConstants.productJoinAffiliate,
      {'product_id': productId},
    );
    final map = ApiBody.asMap(response.body) ?? {};
    final data = map['data'] is Map
        ? Map<String, dynamic>.from(map['data'] as Map)
        : <String, dynamic>{};
    final code = (map['coupon_code'] ?? data['coupon_code'] ?? '').toString();
    final message = (map['message'] ?? '').toString().trim();
    final ok = response.statusCode == 200 &&
        map['success'] != false &&
        code.isNotEmpty;
    return AffiliateJoinResult(
      ok: ok,
      alreadyJoined: map['already_joined'] == true ||
          map['already_joined']?.toString() == '1',
      code: code,
      percent: double.tryParse(
              '${map['commission_percent'] ?? data['commission_percent'] ?? 0}') ??
          0,
      message: message,
    );
  }

  Future<AffiliateCouponResult> validateCoupon({
    required String code,
    required List<int> productIds,
    required double total,
  }) async {
    final response = await apiService.postPublic(
      AppConstants.productValidateCoupon,
      {
        'code': code,
        'product_ids': productIds,
        'total': total,
      },
    );
    final map = ApiBody.asMap(response.body) ?? {};
    final data = map['data'] is Map
        ? Map<String, dynamic>.from(map['data'] as Map)
        : <String, dynamic>{};
    final message = (map['message'] ?? '').toString().trim();
    final returned = (map['coupon_code'] ?? data['coupon_code'] ?? code).toString();
    final ok = response.statusCode == 200 && map['success'] != false;
    return AffiliateCouponResult(ok: ok, code: returned, message: message);
  }
}
