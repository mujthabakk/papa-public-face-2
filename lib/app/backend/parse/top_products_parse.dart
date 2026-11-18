import 'package:salon_user/app/backend/api/api.dart';
import 'package:salon_user/app/helper/shared_pref.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/util/constant.dart';

class TopProductsParser {
  final SharedPreferencesManager sharedPreferencesManager;
  final ApiService apiService;

  TopProductsParser(
      {required this.sharedPreferencesManager, required this.apiService});

  /// View-all catalog. Prefer the full list, then the home subset.
  Future<Response> getTopProducts() async {
    final all = await apiService.postPublic(
      AppConstants.getProductsAll,
      {'limit': 100},
      includeUid: false,
    );
    if (all.statusCode == 200) return all;
    try {
      final home = await apiService.postPublic(
          AppConstants.getProductsPublicHome, {},
          includeUid: false);
      if (home.statusCode == 200) return home;
    } catch (_) {}
    return apiService.postPublic(AppConstants.getTopProducts, {},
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
