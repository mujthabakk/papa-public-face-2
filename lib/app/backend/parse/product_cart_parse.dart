import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/api/api.dart';
import 'package:salon_user/app/backend/models/products_list_model.dart';
import 'package:salon_user/app/helper/shared_pref.dart';
import 'package:salon_user/app/util/constant.dart';

class ProductCartParser {
  final SharedPreferencesManager sharedPreferencesManager;
  final ApiService apiService;

  ProductCartParser(
      {required this.apiService, required this.sharedPreferencesManager});

  Future<Response> cartAmount(List<Map<String, dynamic>> orders) async {
    final body = <String, dynamic>{'orders': orders};
    if (orders.length == 1) {
      body['id'] = orders.first['id'];
      body['product_id'] = orders.first['id'];
      body['quantity'] = orders.first['quantity'];
      body['qty'] = orders.first['quantity'];
    }
    Response? last;
    for (final path in [
      AppConstants.productCartAmount,
      AppConstants.productGetCartAmount,
      AppConstants.productCartAmountAlias,
      AppConstants.productCheckStock,
    ]) {
      last = await apiService.postPublic(path, body, includeUid: false);
      if (last.statusCode == 200) return last;
    }
    return last ?? const Response(statusCode: 1);
  }

  void saveProduct(List<ProductsListModel> product) {
    List<String> carts = [];
    for (var cartModel in product) {
      carts.add(jsonEncode(cartModel));
    }
    debugPrint('saved product cart $carts');
    sharedPreferencesManager.putStringList('savedProducts', carts);
  }

  int getShippingMethod() {
    return sharedPreferencesManager.getInt('shipping') ??
        AppConstants.defaultShippingMethod;
  }

  List<ProductsListModel> getProduct() {
    List<String>? carts = [];
    if (sharedPreferencesManager.isKeyExists('savedProducts')) {
      carts = sharedPreferencesManager.getStringList('savedProducts');
    }
    List<ProductsListModel> cartList = <ProductsListModel>[];
    carts?.forEach((element) {
      var data = jsonDecode(element);
      cartList.add(ProductsListModel.fromJson(data));
    });
    return cartList;
  }

  double getAllowedDeliveryRadius() {
    return sharedPreferencesManager.getDouble('allowDistance') ??
        AppConstants.defaultDeliverRadius;
  }

  bool isLoggedIn() {
    return sharedPreferencesManager.getString('uid') != null &&
            sharedPreferencesManager.getString('uid') != ''
        ? true
        : false;
  }

  double shippingPrice() {
    return sharedPreferencesManager.getDouble('shippingPrice') ?? 0.0;
  }

  double freeOrderPrice() {
    return sharedPreferencesManager.getDouble('free') ?? 0.0;
  }

  double taxOrderPrice() {
    return sharedPreferencesManager.getDouble('tax') ?? 0.0;
  }

  double serviceChargePrice() {
    return sharedPreferencesManager.getDouble('serviceCharge') ?? 0.0;
  }

  String getEmail() {
    return sharedPreferencesManager.getString('email') ?? '';
  }

  String getPhone() {
    return sharedPreferencesManager.getString('phone') ?? '';
  }

  String getName() {
    String firstName = sharedPreferencesManager.getString('first_name') ?? '';
    String lastName = sharedPreferencesManager.getString('last_name') ?? '';
    return '$firstName $lastName';
  }

  String getFirstName() {
    return sharedPreferencesManager.getString('first_name') ?? '';
  }

  String getLastName() {
    return sharedPreferencesManager.getString('last_name') ?? '';
  }

  String getAppLogo() {
    return sharedPreferencesManager.getString('appLogo') ?? '';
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
