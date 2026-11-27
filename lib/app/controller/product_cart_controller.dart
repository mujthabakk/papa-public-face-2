import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/api/api_response.dart';
import 'package:salon_user/app/backend/models/products_list_model.dart';
import 'package:salon_user/app/backend/parse/product_cart_parse.dart';
import 'package:salon_user/app/controller/tabs_controller.dart';
import 'package:salon_user/app/util/constant.dart';

class ProductCartController extends GetxController implements GetxService {
  final ProductCartParser parser;

  List<ProductsListModel> _savedInCart = <ProductsListModel>[];
  List<ProductsListModel> get savedInCart => _savedInCart;

  double _totalPrice = 0.0;
  double get totalPrice => _totalPrice;

  double _grandTotal = 0.0;
  double get grandTotal => _grandTotal;

  double _walletDiscount = 0.0;
  double get walletDiscount => _walletDiscount;

  double taxAmount = 0.0;
  double taxableValue = 0.0;
  String taxTypeLabel = 'Tax';
  double _orderTax = 0.0;
  double get orderTax => _orderTax;

  double _serviceCharge = 0.0;
  double get serviceCharge => _serviceCharge;

  double _orderPrice = 0.0;
  double get orderPrice => _orderPrice;

  double _shippingPrice = 0.0;
  double get shippingPrice => _shippingPrice;

  double quotedOriginal = 0;
  double quotedTaxable = 0;
  double quotedGst = 0;
  double quotedDelivery = 0;
  double quotedItems = 0;
  double quotedTotal = 0;
  bool hasCartQuote = false;
  bool checkoutBlocked = false;
  String stockMessage = '';

  double get displayOriginal =>
      hasCartQuote ? quotedOriginal : _sum((p) => p.lineOriginal);
  double get displayTaxable =>
      hasCartQuote ? quotedTaxable : _sum((p) => p.lineTaxable);
  double get displayGst => hasCartQuote ? quotedGst : _sum((p) => p.lineGst);
  double get displayDelivery =>
      hasCartQuote ? quotedDelivery : _sum((p) => p.deliveryCharge);
  double get displayTotal =>
      hasCartQuote ? quotedTotal : _sum((p) => p.lineTotal);

  double _freeShipping = 0.0;
  double get freeShipping => _freeShipping;

  String currencySide = AppConstants.defaultCurrencySide;
  String currencySymbol = AppConstants.defaultCurrencySymbol;

  int _shippingMethod = AppConstants.defaultShippingMethod;
  int get shippingMethod => _shippingMethod;

  bool isWalletChecked = false;

  ProductCartController({required this.parser});

  @override
  void onInit() {
    super.onInit();
    _shippingPrice = parser.shippingPrice();
    _shippingMethod = parser.getShippingMethod();
    _freeShipping = parser.freeOrderPrice();
    _orderTax = parser.taxOrderPrice();
    _serviceCharge = parser.serviceChargePrice();
  }

  void getCart() {
    _savedInCart = [];
    _savedInCart.addAll(parser.getProduct());
    calcuate();
    refreshQuote();
    update();
  }

  void addItem(ProductsListModel product) {
    _savedInCart.add(product);
    parser.saveProduct(_savedInCart);
    calcuate();
    refreshQuote();
    update();
  }

  void removeItem(ProductsListModel product) {
    _savedInCart.removeWhere(
        (element) => element.id == product.id && element.name == product.name);
    parser.saveProduct(_savedInCart);
    calcuate();
    update();
  }

  void deleteFromList(ProductsListModel product) {
    _savedInCart.removeWhere(
        (element) => element.id == product.id && element.name == product.name);
    parser.saveProduct(_savedInCart);
    calcuate();
    update();
  }

  bool checkProductInCart(int id) {
    return savedInCart.where((element) => element.id == id).isNotEmpty;
  }

  double _sum(double Function(ProductsListModel) pick) {
    var total = 0.0;
    for (final item in _savedInCart) {
      total += pick(item);
    }
    return double.parse(total.toStringAsFixed(2));
  }

  void calcuate() {
    _totalPrice = _sum((p) => p.lineAmount);
    taxableValue = displayTaxable;
    taxAmount = displayGst;
    taxTypeLabel = 'GST';
    quotedDelivery = displayDelivery;
    _grandTotal = displayTotal;
    _totalPrice = double.parse(_totalPrice.toStringAsFixed(2));
    _grandTotal = double.parse(_grandTotal.toStringAsFixed(2));
    update();
  }

  calculateAllCharge() {
    calcuate();
  }

  Future<bool> refreshQuote() async {
    if (_savedInCart.isEmpty) {
      hasCartQuote = false;
      checkoutBlocked = false;
      stockMessage = '';
      quotedOriginal = 0;
      quotedTaxable = 0;
      quotedGst = 0;
      quotedDelivery = 0;
      quotedItems = 0;
      quotedTotal = 0;
      calcuate();
      return true;
    }
    try {
      final orders = _savedInCart
          .map((p) => {'id': p.id, 'quantity': p.quantity < 1 ? 1 : p.quantity})
          .toList();
      final response = await parser.cartAmount(orders);
      if (response.statusCode != 200) {
        calcuate();
        return !checkoutBlocked;
      }
      final map = ApiBody.asMap(response.body) ?? {};
      final data = map['data'];
      final root = Map<String, dynamic>.from(map);
      if (data is Map) root.addAll(Map<String, dynamic>.from(data));
      final rawItems = root['items'] ??
          root['products'] ??
          root['orders'] ??
          (data is List ? data : null);
      final items = ApiBody.asItemList(rawItems,
          keys: const ['items', 'products', 'orders', 'data']);
      final lineItems = items.whereType<Map>().where((row) {
        return row.containsKey('quantity_amount') ||
            row.containsKey('total_amount') ||
            row.containsKey('unit_amount') ||
            row.containsKey('delivery_charge');
      }).toList();
      for (final item in _savedInCart) {
        item.stockBlocked = false;
        item.stockMessage = '';
      }
      if (lineItems.isNotEmpty) {
        for (final raw in lineItems) {
          final row = Map<String, dynamic>.from(raw);
          final id = int.tryParse('${row['id'] ?? row['product_id'] ?? ''}');
          ProductsListModel? line;
          for (final item in _savedInCart) {
            if (item.id == id) line = item;
          }
          line?.applyQuote(row);
        }
      } else if (_savedInCart.length == 1) {
        _savedInCart.first.applyQuote(root);
      }
      double? rootNum(List<String> keys) {
        for (final key in keys) {
          final value = double.tryParse('${root[key] ?? ''}');
          if (value != null) return value;
        }
        return null;
      }

      quotedItems = rootNum(const ['quantity_amount']) ?? _sum((p) => p.lineAmount);
      quotedOriginal =
          rootNum(const ['original_amount']) ?? _sum((p) => p.lineOriginal);
      quotedTaxable = rootNum(const ['taxable', 'taxable_amount']) ??
          _sum((p) => p.lineTaxable);
      quotedGst = rootNum(const ['gst', 'tax']) ?? _sum((p) => p.lineGst);
      quotedDelivery = rootNum(const [
            'delivery_charge',
            'delivery_charges',
            'shipping_charge',
            'delivery_fee',
          ]) ??
          _sum((p) => p.deliveryCharge);
      quotedTotal = rootNum(const ['total_amount', 'grand_total']) ??
          double.parse((quotedItems + quotedDelivery).toStringAsFixed(2));
      hasCartQuote = true;
      final ok = root['ok'] != false && root['success'] != false;
      final message =
          (root['stock_message'] ?? root['message'] ?? '').toString().trim();
      checkoutBlocked = !ok || _savedInCart.any((p) => p.outOfStock);
      stockMessage = message.isNotEmpty
          ? message
          : (checkoutBlocked ? 'Stock not available' : '');
      parser.saveProduct(_savedInCart);
      calcuate();
      return !checkoutBlocked;
    } catch (e) {
      debugPrint('cartAmount: $e');
      calcuate();
      return !checkoutBlocked;
    }
  }

  Future<bool> changeQuantity(ProductsListModel product, int nextQty) async {
    final index = _savedInCart.indexWhere((element) => element.id == product.id);
    if (index < 0) return false;
    if (nextQty <= 0) {
      removeItem(product);
      await refreshQuote();
      return true;
    }
    final max = _savedInCart[index].maxQty ?? 0;
    if (max > 0 && nextQty > max) {
      _savedInCart[index].stockBlocked = true;
      _savedInCart[index].stockMessage = 'Stock not available';
      checkoutBlocked = true;
      stockMessage = 'Stock not available';
      update();
      return false;
    }
    final previous = _savedInCart[index].quantity;
    _savedInCart[index].quantity = nextQty;
    _savedInCart[index].stockBlocked = false;
    parser.saveProduct(_savedInCart);
    final allowed = await refreshQuote();
    if (allowed) return true;
    if (index >= _savedInCart.length) return false;
    final cap = _savedInCart[index].maxQty ?? 0;
    _savedInCart[index].quantity = cap > 0 && nextQty > cap ? cap : previous;
    _savedInCart[index].stockBlocked = true;
    if (stockMessage.isEmpty) stockMessage = 'Stock not available';
    parser.saveProduct(_savedInCart);
    if (_savedInCart[index].quantity != nextQty) {
      await refreshQuote();
    }
    _savedInCart[index].stockMessage = 'Stock not available';
    stockMessage = 'Stock not available';
    checkoutBlocked = _savedInCart.any((p) => p.outOfStock);
    update();
    return false;
  }

  int getQuantity(int id) {
    final index = savedInCart
        .indexWhere((element) => element.id == id && element.quantity >= 1);
    return index >= 0 ? savedInCart[index].quantity : 0;
  }

  void addQuantity(ProductsListModel product) {
    int index = savedInCart.indexWhere((element) => element.id == product.id);
    if (product.quantity <= 0) {
      removeItem(product);
    }
    _savedInCart[index].quantity = product.quantity;
    parser.saveProduct(_savedInCart);
    calcuate();
    update();
  }

  int getFreelancerId(ProductsListModel product) {
    return savedInCart[0].freelacerId as int;
  }

  void clearCart() {
    _savedInCart = [];
    _totalPrice = 0.0;
    _grandTotal = 0.0;
    _walletDiscount = 0.0;
    _orderPrice = 0.0;
    parser.saveProduct(_savedInCart);
    getCart();
    update();
    
    // Update tabs controller cart badge
    try {
      Get.find<TabsController>().updateCartValue();
    } catch (e) {
      // TabsController might not be available in some contexts
    }
  }
}
