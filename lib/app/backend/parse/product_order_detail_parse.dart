/*Papabear*/
import 'package:salon_user/app/backend/api/api.dart';
import 'package:salon_user/app/helper/shared_pref.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/util/constant.dart';

class ProductOrderDetailParser {
  final SharedPreferencesManager sharedPreferencesManager;
  final ApiService apiService;

  ProductOrderDetailParser(
      {required this.apiService, required this.sharedPreferencesManager});

  Future<Response> getOrderDetails(var body) async {
    var response = await apiService.postPrivate(
        AppConstants.getProductOrderInfo,
        body,
        sharedPreferencesManager.getString('token') ?? '');
    return response;
  }

  Future<Response> updateProductOrder(var body) async {
    var response = await apiService.postPrivate(AppConstants.updateProductOrder,
        body, sharedPreferencesManager.getString('token') ?? '');
    return response;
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

  Future<String?> getReceiptLink(int id) async {
    final response = await apiService.postPrivate(AppConstants.invoiceGetLink,
        {'type': 'product_order_receipt', 'id': id}, getToken());
    final body = response.body;
    if (response.statusCode != 200 || body is! Map || body['data'] is! Map) {
      return null;
    }
    return body['data']['url']?.toString();
  }

  String getToken() {
    return sharedPreferencesManager.getString('token') ?? '';
  }

  int getAdminId() {
    return sharedPreferencesManager.getInt('supportUID') ?? 0;
  }

  String getAdminName() {
    return sharedPreferencesManager.getString('supportName') ?? '';
  }
}
