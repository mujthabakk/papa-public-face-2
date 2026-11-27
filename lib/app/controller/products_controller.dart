import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/api/handler.dart';
import 'package:salon_user/app/backend/models/products_list_model.dart';
import 'package:salon_user/app/backend/parse/products_parse.dart';
import 'package:salon_user/app/controller/cart_controller.dart';
import 'package:salon_user/app/controller/home_controller.dart';
import 'package:salon_user/app/controller/product_cart_controller.dart';
import 'package:salon_user/app/controller/products_details_controller.dart';
import 'package:salon_user/app/controller/sortby_controller.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/constant.dart';
import 'package:salon_user/app/util/toast.dart';

class ProductsController extends GetxController implements GetxService {
  final ProductsParser parser;

  List<ProductsListModel> _productsList = <ProductsListModel>[];
  List<ProductsListModel> get productsList => _productsList;

  String currencySide = AppConstants.defaultCurrencySide;
  String currencySymbol = AppConstants.defaultCurrencySymbol;

  String selectedCateId = '';
  String selectedSubCateId = '';

  bool apiCalled = false;
  var selectedSort = ''.obs;

  ProductsController({required this.parser});

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args is List && args.isNotEmpty) {
      selectedCateId = args[0]?.toString() ?? '';
      if (args.length > 1) {
        selectedSubCateId = args[1]?.toString() ?? '';
      }
    }
    update();
    debugPrint('cate id == $selectedCateId');
    debugPrint('sub cate id == $selectedSubCateId');
    getDataFromCategories();
    currencySide = parser.getCurrencySide();
    currencySymbol = parser.getCurrencySymbol();
  }

  Future<void> getDataFromCategories() async {
    final cateId = int.tryParse(selectedCateId) ?? 0;
    final subCateId = int.tryParse(selectedSubCateId) ?? 0;
    var param = {
      "cate_id": selectedCateId,
      "sub_cate_id": selectedSubCateId,
    };
    // PDF: getProducts by cate/sub; fall back to getAll with same filters.
    Response response = await parser.getproductsByIdAndCateId(param);
    if (response.statusCode != 200) {
      response = await parser.getAllProducts(
        cateId: cateId > 0 ? cateId : null,
        subCateId: subCateId > 0 ? subCateId : null,
      );
    }
    apiCalled = true;

    if (response.statusCode == 200) {
      _productsList = [];
      final map = response.body is Map
          ? Map<String, dynamic>.from(response.body as Map)
          : <String, dynamic>{};
      final body = map['data'] ?? map['products'] ?? response.body;
      final list = body is List
          ? body
          : (body is Map
              ? (body['products'] ?? body['data'] ?? body['items'])
              : null);
      if (list is List) {
        for (final data in list) {
          if (data is! Map) continue;
          try {
            _productsList.add(
              ProductsListModel.fromJson(Map<String, dynamic>.from(data)),
            );
          } catch (e) {
            debugPrint('skip product: $e');
          }
        }
      }
      _productsList.removeWhere((product) => product.status == 0);

      checkCartData();
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  void checkCartData() {
    for (var element in _productsList) {
      debugPrint(element.id.toString());
      debugPrint(Get.find<ProductCartController>()
          .checkProductInCart(element.id as int)
          .toString());
      if (Get.find<ProductCartController>()
              .checkProductInCart(element.id as int) ==
          true) {
        debugPrint('Chhe HOo');
        element.quantity =
            Get.find<ProductCartController>().getQuantity(element.id as int);
        debugPrint(element.quantity.toString());
      } else {
        element.quantity = 0;
      }
    }
    update();
  }

  void addToCart(int index) {
    if (_productsList[index].outOfStock) {
      showToast('Out of stock'.tr);
      return;
    }
    if (Get.find<ProductCartController>().savedInCart.isEmpty) {
      _productsList[index].quantity = 1;
      Get.find<ProductCartController>().addItem(_productsList[index]);
      checkCartData();
      update();
    } else {
      int freelancerId = Get.find<ProductCartController>()
          .getFreelancerId(_productsList[index]);
      if (freelancerId == _productsList[index].freelacerId) {
        _productsList[index].quantity = 1;
        Get.find<ProductCartController>().addItem(_productsList[index]);
        checkCartData();
        update();
      } else {
        showToast('Your cart already has products from another store. Clear the cart to add this one.'.tr);
        update();
      }
    }
    Get.find<HomeController>().checkCartData();
  }

  void updateProductQuantity(int index) {
    _productsList[index].quantity = _productsList[index].quantity + 1;
    Get.find<ProductCartController>().addQuantity(_productsList[index]);
    checkCartData();
    Get.find<HomeController>().checkCartData();
    update();
  }

  void updateProductQuantityRemove(int index) {
    if (_productsList[index].quantity == 1) {
      _productsList[index].quantity = 0;
      Get.find<ProductCartController>().removeItem(_productsList[index]);
      // Get.find<TabsController>().updateCartValue();
    } else {
      _productsList[index].quantity = _productsList[index].quantity - 1;
      Get.find<ProductCartController>().addQuantity(_productsList[index]);
    }
    checkCartData();
    Get.find<HomeController>().checkCartData();
    update();
  }

  void onProductsDetails(int id) {
    Get.delete<ProductsDetailsController>(force: true);
    Get.toNamed(AppRouter.getProductsDetailsRoutes(), arguments: [id]);
  }

  void onSortBy() {
    Get.delete<SortByController>(force: true);
    Get.toNamed(AppRouter.getSortByRoutes());
  }

  Future<void> onCart() async {
    Get.delete<CartController>(force: true);
    await Get.toNamed(AppRouter.getCartRoutes());
    // Refresh cart data when returning from cart screen
    checkCartData();
    update();
  }

  void sortProducts(String criteria) {
    selectedSort.value = criteria;

    switch (criteria) {
      case 'rating':
        _productsList.sort((a, b) => b.rating!.compareTo(a.rating!));
        break;
      case 'low_to_high':
        _productsList.sort((a, b) => a.sellPrice!.compareTo(b.sellPrice!));
        break;
      case 'high_to_low':
        _productsList.sort((a, b) => b.sellPrice!.compareTo(a.sellPrice!));
        break;
      case 'a_to_z':
        _productsList.sort((a, b) => a.name!.compareTo(b.name!));
        break;
      case 'z_to_a':
        _productsList.sort((a, b) => b.name!.compareTo(a.name!));
        break;
      case 'discount':
        _productsList.sort((a, b) => b.discount!.compareTo(a.discount!));
        break;
    }

    update();
  }
}
