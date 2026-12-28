import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/models/products_list_model.dart';
import 'package:salon_user/app/backend/parse/cart_parse.dart';
import 'package:salon_user/app/controller/categories_controller.dart';
import 'package:salon_user/app/controller/home_controller.dart';
import 'package:salon_user/app/controller/login_controller.dart';
import 'package:salon_user/app/controller/product_cart_controller.dart';
import 'package:salon_user/app/controller/product_payment_controller.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/constant.dart';
import 'package:salon_user/app/util/toast.dart';

class CartController extends GetxController implements GetxService {
  final CartParser parser;

  List<ProductsListModel> _savedInCart = <ProductsListModel>[];
  List<ProductsListModel> get savedInCart => _savedInCart;

  String currencySide = AppConstants.defaultCurrencySide;
  String currencySymbol = AppConstants.defaultCurrencySymbol;
  CartController({required this.parser});

  @override
  void onInit() {
    super.onInit();
    currencySide = parser.getCurrencySide();
    currencySymbol = parser.getCurrencySymbol();
    _savedInCart = Get.find<ProductCartController>().savedInCart;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (isClosed) return;
      await Get.find<ProductCartController>().refreshQuote();
      if (isClosed) return;
      _savedInCart = Get.find<ProductCartController>().savedInCart;
      update();
    });
  }

  void deleteProductFromCart(int index) {
    Get.find<ProductCartController>().removeItem(_savedInCart[index]);
    _savedInCart = Get.find<ProductCartController>().savedInCart;
    Get.find<HomeController>().checkCartData();
    checkCartItems();
    update();
  }

  Future<void> updateProductQuantity(int index) async {
    final item = _savedInCart[index];
    if (!item.canIncrease) {
      showToast(item.stockMessage.isEmpty
          ? 'Stock not available'.tr
          : item.stockMessage);
      return;
    }
    final ok = await Get.find<ProductCartController>()
        .changeQuantity(item, item.quantity + 1);
    _savedInCart = Get.find<ProductCartController>().savedInCart;
    if (!ok) {
      final message = Get.find<ProductCartController>().stockMessage;
      showToast(message.isEmpty ? 'Stock not available'.tr : message);
    }
    Get.find<HomeController>().checkCartData();
    checkCartItems();
    update();
  }

  Future<void> updateProductQuantityRemove(int index) async {
    final item = _savedInCart[index];
    await Get.find<ProductCartController>()
        .changeQuantity(item, item.quantity - 1);
    _savedInCart = Get.find<ProductCartController>().savedInCart;
    Get.find<HomeController>().checkCartData();
    checkCartItems();
    update();
  }

  void checkCartItems() {
    if (Get.find<ProductCartController>().savedInCart.isEmpty) {
      Get.find<CategoriesController>().updateScreen();
      var context = Get.context as BuildContext;
      Navigator.of(context).pop(true);
    }
  }

  void onCheckout() {
    final cart = Get.find<ProductCartController>();
    if (cart.checkoutBlocked || cart.savedInCart.any((p) => p.outOfStock)) {
      showToast(cart.stockMessage.isEmpty
          ? 'Stock not available'.tr
          : cart.stockMessage);
      return;
    }
    if (parser.isLogin() == true) {
      Get.delete<ProductPaymentController>(force: true);
      Get.toNamed(AppRouter.getProductPayment());
    } else {
      Get.delete<LoginController>(force: true);
      AppRouter.openLogin(thenOpen: [AppRouter.getProductPayment()]);
    }
  }

  double getFinalTotal(int index) {
    return savedInCart[index].lineAmount;
  }
}
