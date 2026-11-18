/*Papabear*/
import 'package:salon_user/app/backend/api/api.dart';
import 'package:salon_user/app/helper/shared_pref.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/util/constant.dart';

class ProductsParser {
  final SharedPreferencesManager sharedPreferencesManager;
  final ApiService apiService;

  ProductsParser(
      {required this.apiService, required this.sharedPreferencesManager});

  String _withQuery(String path, Map<String, dynamic> params) {
    final parts = <String>[];
    params.forEach((key, value) {
      if (value == null) return;
      final text = value.toString().trim();
      if (text.isEmpty) return;
      parts.add('$key=${Uri.encodeQueryComponent(text)}');
    });
    if (parts.isEmpty) return path;
    return '$path?${parts.join('&')}';
  }

  Future<Response> getproductsByIdAndCateId(var body) async {
    final payload = body is Map
        ? Map<String, dynamic>.from(body)
        : <String, dynamic>{};
    // PDF: cate_id / sub_cate_id / limit. No distance, and uid is seller-only.
    payload.remove('lat');
    payload.remove('lng');
    final public = await apiService.postPublic(
        AppConstants.getProductsByIdAndCateId, payload,
        includeUid: false);
    if (public.statusCode == 200) return public;
    final get = await apiService.getPublic(
        _withQuery(AppConstants.getProductsByIdAndCateId, payload),
        includeUid: false);
    if (get.statusCode == 200) return get;
    return apiService.postPrivate(
        AppConstants.getProductsByIdAndCateId,
        payload,
        sharedPreferencesManager.getString('token') ?? '');
  }

  Future<Response> getPublicHome([Map<String, dynamic>? extra]) async {
    final body = <String, dynamic>{...?extra}
      ..remove('lat')
      ..remove('lng')
      ..remove('uid');
    final post = await apiService.postPublic(
        AppConstants.getProductsPublicHome, body,
        includeUid: false);
    if (post.statusCode == 200) return post;
    return apiService.getPublic(AppConstants.getProductsPublicHome,
        includeUid: false);
  }

  Future<Response> getAllProducts({
    int? cateId,
    int? subCateId,
    int? sellerUid,
    String? q,
    int limit = 40,
  }) async {
    // PDF: uid aliases seller_id / freelancer_id / freelacer_id; q aliases search/keyword.
    final query = (q ?? '').trim();
    final body = <String, dynamic>{
      if (cateId != null && cateId > 0) 'cate_id': cateId,
      if (subCateId != null && subCateId > 0) 'sub_cate_id': subCateId,
      if (sellerUid != null && sellerUid > 0) ...{
        'uid': sellerUid,
        'seller_id': sellerUid,
        'freelancer_id': sellerUid,
        'freelacer_id': sellerUid,
      },
      if (query.isNotEmpty) ...{
        'q': query,
        'search': query,
        'keyword': query,
      },
      'limit': limit.clamp(1, 100),
    };
    final post = await apiService.postPublic(AppConstants.getProductsAll, body,
        includeUid: false);
    if (post.statusCode == 200) return post;
    return apiService.getPublic(_withQuery(AppConstants.getProductsAll, body),
        includeUid: false);
  }

  Future<Response> searchProducts(String q) async {
    final query = q.trim();
    // PDF: q required (aliases search / keyword). No distance filter.
    final body = {
      'q': query,
      'search': query,
      'keyword': query,
    };
    final post = await apiService.postPublic(
        AppConstants.getProductsSearch, body,
        includeUid: false);
    if (post.statusCode == 200) return post;
    return apiService.getPublic(
        '${AppConstants.getProductsSearch}?q=${Uri.encodeQueryComponent(query)}',
        includeUid: false);
  }

  Future<Response> getBySeller(int sellerUid) async {
    // PDF: id required; aliases uid/seller_id; routes getBySeller /
    // getFreelancerProducts / getSellerProducts.
    final body = {
      'id': sellerUid,
      'uid': sellerUid,
      'seller_id': sellerUid,
      'freelancer_id': sellerUid,
      'freelacer_id': sellerUid,
    };
    for (final path in [
      AppConstants.getProductsBySeller,
      AppConstants.getProductsFreelancerProducts,
      AppConstants.getProductsSellerProducts,
    ]) {
      final post =
          await apiService.postPublic(path, body, includeUid: false);
      if (post.statusCode == 200) return post;
      final get = await apiService.getPublic('$path?id=$sellerUid',
          includeUid: false);
      if (get.statusCode == 200) return get;
    }
    return apiService.postPublic(AppConstants.getProductsBySeller, body,
        includeUid: false);
  }

  Future<Response> getSellers() async {
    // PDF aliases: getSellers / getStores / getProductSellers
    for (final path in [
      AppConstants.getProductsSellers,
      AppConstants.getProductsStores,
      AppConstants.getProductsProductSellers,
    ]) {
      final get = await apiService.getPublic(path, includeUid: false);
      if (get.statusCode == 200) return get;
      final post = await apiService.postPublic(path, {}, includeUid: false);
      if (post.statusCode == 200) return post;
    }
    return apiService.getPublic(AppConstants.getProductsSellers,
        includeUid: false);
  }

  Future<Response> getProductOffersActive() async {
    final post = await apiService.postPublic(
        AppConstants.getProductOffersActive, {},
        includeUid: false);
    if (post.statusCode == 200) return post;
    return apiService.getPublic(AppConstants.getProductOffersPublic,
        includeUid: false);
  }

  double getLat() {
    return sharedPreferencesManager.getDouble('lat') ?? 0.0;
  }

  double getLng() {
    return sharedPreferencesManager.getDouble('lng') ?? 0.0;
  }

  String getCurrencyCode() {
    return sharedPreferencesManager.getString('currencyCode') ??
        AppConstants.defaultCurrencyCode;
  }

  String getCurrencySide() {
    return sharedPreferencesManager.getString('currencySide') ??
        AppConstants.defaultCurrencySide;
  }

  String getCurrencySymbol() {
    return sharedPreferencesManager.getString('currencySymbol') ??
        AppConstants.defaultCurrencySymbol;
  }
}
