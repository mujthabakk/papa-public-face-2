import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:jiffy/jiffy.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:salon_user/app/backend/api/api_response.dart';
import 'package:salon_user/app/backend/api/handler.dart';
import 'package:salon_user/app/backend/models/address_model.dart';
import 'package:salon_user/app/backend/models/coupons_model.dart';
import 'package:salon_user/app/controller/service_cart_controller.dart';
import 'package:salon_user/app/backend/models/individual_model.dart';
import 'package:salon_user/app/backend/models/owner_info_model.dart';
import 'package:salon_user/app/backend/models/owner_user_model.dart';
import 'package:salon_user/app/backend/models/payment_models.dart';
import 'package:salon_user/app/backend/models/products_model.dart';
import 'package:salon_user/app/backend/models/salon_details_model.dart';
import 'package:salon_user/app/backend/models/pricing_model.dart';
import 'package:salon_user/app/backend/parse/pricing_parse.dart';
import 'package:salon_user/app/backend/parse/product_payment_parse.dart';
import 'package:salon_user/app/controller/address_list_controller.dart';
import 'package:salon_user/app/controller/coupon_controller.dart';
import 'package:salon_user/app/controller/product_cart_controller.dart';
import 'package:salon_user/app/controller/product_order_controller.dart';
import 'package:salon_user/app/controller/tabs_controller.dart';
import 'package:salon_user/app/env.dart';
import 'package:salon_user/app/helper/country_payment.dart';
import 'package:salon_user/app/helper/discount_rules.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/constant.dart';
import 'package:salon_user/app/util/theme.dart';
import 'package:salon_user/app/util/toast.dart';

class ProductPaymentController extends GetxController implements GetxService {
  final ProductPaymentParser parser;
  String title = 'Payment'.tr;
  bool checkPremium = false;

  bool isChecked = false;
  bool apiCalled = false;
  bool paymentAPICalled = false;

  ProductsModel _productInfo = ProductsModel();
  ProductsModel get productInfo => _productInfo;

  List<PaymentModel> _paymentList = <PaymentModel>[];
  List<PaymentModel> get paymentList => _paymentList;

  List<AddressModel> _addressList = <AddressModel>[];
  List<AddressModel> get addressList => _addressList;

  late CouponsModel _selectedCoupon = CouponsModel();
  CouponsModel get selectedCoupon => _selectedCoupon;

  SalonDetailsModel _salonInfo = SalonDetailsModel();
  SalonDetailsModel get salonInfo => _salonInfo;

  IndividualModel _individualInfo = IndividualModel();
  IndividualModel get individualInfo => _individualInfo;

  OwnerInfoModel _ownerInfo = OwnerInfoModel();
  OwnerInfoModel get ownerInfo => _ownerInfo;

  OwnerUserModel _ownerUser = OwnerUserModel();
  OwnerUserModel get ownerUser => _ownerUser;

  AddressModel _addressInfo = AddressModel();
  AddressModel get addressInfo => _addressInfo;

  String currencySide = AppConstants.defaultCurrencySide;
  String currencySymbol = AppConstants.defaultCurrencySymbol;

  double _discount = 0.0;
  double get discount => _discount;

  int paymentId = 0;
  String payMethodName = '';
  bool codEnabled = true;
  bool onlineEnabled = true;
  double distance = 0.0;

  String selectedAddressId = '';
  bool haveAddress = false;

  String offerId = '';
  String offerName = '';
  String affiliateCode = '';

  bool get hasCoupon {
    final code = (_selectedCoupon.code ?? '').trim();
    final name = offerName.trim();
    return code.isNotEmpty ||
        affiliateCode.trim().isNotEmpty ||
        (_selectedCoupon.id ?? 0) > 0 ||
        (name.isNotEmpty && name != 'null');
  }

  String salonId = '';
  int ownerId = 0;
  String ownerType = '';

  double _ownerLat = 0.0;
  double get ownerLat => _ownerLat;

  double _ownerLng = 0.0;
  double get ownerLng => _ownerLng;

  final notesEditor = TextEditingController();

  bool haveFairDeliveryRadius = false;

  double _deliveryPrice = 0.0;
  double get deliveryPrice => _deliveryPrice;

  double _grandTotal = 0.0;
  double get grandTotal => _grandTotal;

  bool isWalletChecked = false;
  double balance = 0.0;
  double walletDiscount = 0.0;
  double taxAmount = 0.0;
  double taxableValue = 0.0;
  bool taxInclusive = true;
  PricingOrderFields? orderFields;

  late Razorpay _razorpay;

  ProductPaymentController({required this.parser});

  @override
  void onInit() {
    super.onInit();
    _productInfo = ProductsModel();
    _selectedCoupon = CouponsModel();
    _salonInfo = SalonDetailsModel();
    _individualInfo = IndividualModel();
    _discount = 0;
    _ownerLat = 0;
    _ownerLng = 0;
    _grandTotal = 0;
    currencySide = parser.getCurrencySide();
    currencySymbol = parser.getCurrencySymbol();
    getMyWalletAmount();
    getFreelancerByID();
    getSavedAddress();
    _applyPendingOfferCoupon();

    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  /// Coupon picked on the Offers page carries over to checkout.
  /// Service-only offers are skipped for product orders.
  void _applyPendingOfferCoupon() {
    if (!Get.isRegistered<ServiceCartController>()) return;
    final c = Get.find<ServiceCartController>().selectedCoupon;
    final hasCoupon = (c.code ?? '').isNotEmpty || (c.id ?? 0) > 0;
    final serviceOnly =
        c.services.isNotEmpty || (c.serviceIds ?? '').trim().isNotEmpty;
    if (hasCoupon && !serviceOnly) {
      Future.microtask(() => onSaveCoupon(c, ask: false));
    }
  }

  void _clearPendingOfferCoupon() {
    if (Get.isRegistered<ServiceCartController>() &&
        (_selectedCoupon.id ?? 0) > 0 &&
        Get.find<ServiceCartController>().selectedCoupon.id ==
            _selectedCoupon.id) {
      Get.find<ServiceCartController>().onSaveCoupon(CouponsModel());
    }
  }

  @override
  void onClose() {
    _razorpay.clear();
    super.onClose();
  }

  void _closePaymentDialog() {
    while (Get.isDialogOpen == true) {
      Get.back();
    }
  }

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    debugPrint('Razorpay Payment Success: ${response.paymentId}');
    _closePaymentDialog();
    if (response.paymentId != null) {
      verifyRazorpayPurchase(response.paymentId!);
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    debugPrint('Razorpay Error: ${response.code} - ${response.message}');
    _closePaymentDialog();
    final cancelled = (response.message ?? '')
        .toLowerCase()
        .contains('cancelled');
    showToast(cancelled
        ? 'Payment cancelled'.tr
        : 'Payment failed. Please try again.'.tr);
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    debugPrint('External Wallet: ${response.walletName}');
    showToast('External wallet selected: ${response.walletName}');
  }

  Future<void> checkPremiumStatus(String salonId) async {
    var response = await parser.getPremium({"uid": salonId});

    if (response.statusCode == 200) {
      checkPremium = response.body['is_premium'] ?? false;
      debugPrint('premium $checkPremium');
    } else {
      debugPrint('premium $checkPremium');

      ApiChecker.checkApi(response);
    }
    update();
  }

  Future<void> getMyWalletAmount() async {
    Response response = await parser.getMyWalletBalance();
    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
      dynamic body = myMap["data"];
      if (body != null &&
          body != '' &&
          body['balance'] != null &&
          body['balance'] != '') {
        balance = double.tryParse(body['balance'].toString()) ?? 0.0;
        walletDiscount = double.tryParse(body['balance'].toString()) ?? 0.0;
      }
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  void onSelectAddress() {
    Get.delete<AddressListController>(force: true);
    Get.toNamed(AppRouter.getAddressList(),
        arguments: ['product', selectedAddressId]);
  }

  void onSaveAddress(String id) {
    selectedAddressId = id;
    var address =
        _addressList.firstWhere((element) => element.id.toString() == id);
    _addressInfo = address;
    debugPrint('********');
    debugPrint(jsonEncode(_addressInfo));
    debugPrint('********');
    calculateDistance();
    update();
  }

  Future<void> getFreelancerByID() async {
    var response = await parser.getFreelancerByID(
        {"id": Get.find<ProductCartController>().savedInCart[0].freelacerId});
    apiCalled = true;

    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
      _ownerInfo = OwnerInfoModel();
      _ownerUser = OwnerUserModel();

      var body = myMap['info'];
      var userInfo = myMap['data'];

      OwnerUserModel userData = OwnerUserModel.fromJson(userInfo);
      _ownerUser = userData;
      if (_ownerUser.type == 'salon') {
        SalonDetailsModel data = SalonDetailsModel.fromJson(body);
        _salonInfo = data;
        checkPremiumStatus(data.uid.toString());
        ownerId = data.uid as int;
      } else {
        OwnerInfoModel data = OwnerInfoModel.fromJson(body);
        _ownerInfo = data;
        checkPremiumStatus(data.uid.toString());

        ownerId = data.uid as int;
      }

      ownerType = userData.type as String;

      debugPrint('id --------------------------> $ownerId');
      debugPrint('type ------------------------> $ownerType');

      calculateDistance();
      update();
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  void calculateDistance() {
    if (ownerType == 'individual') {
      debugPrint('-------individual');
      debugPrint('Customer ' + addressInfo.lat.toString());
      debugPrint('Customer ' + addressInfo.lng.toString());
      debugPrint('Shop ' + ownerInfo.lat.toString());
      debugPrint('Shop ' + ownerInfo.lng.toString());
      debugPrint('-------');
      if (addressInfo.lat != null &&
          addressInfo.lng != null &&
          ownerInfo.lat != null &&
          ownerInfo.lng != null) {
        debugPrint('have address');
        double storeDistance = 0.0;
        double totalMeters = 0.0;
        storeDistance = Geolocator.distanceBetween(
          double.tryParse(addressInfo.lat.toString()) ?? 0.0,
          double.tryParse(addressInfo.lng.toString()) ?? 0.0,
          double.tryParse(ownerInfo.lat.toString()) ?? 0.0,
          double.tryParse(ownerInfo.lng.toString()) ?? 0.0,
        );
        totalMeters = totalMeters + storeDistance;
        distance = double.parse((storeDistance / 1000).toStringAsFixed(2));
        debugPrint('distance ' + distance.toString());
        debugPrint(
            'allowed distance ' + parser.getAllowedDeliveryRadius().toString());
        if (distance > parser.getAllowedDeliveryRadius()) {
          haveFairDeliveryRadius = false;
          showToast(
              '${'Sorry we deliver the order near to'.tr} ${parser.getAllowedDeliveryRadius()}KM');
        } else {
          _deliveryPrice = Get.find<ProductCartController>().displayDelivery;
          haveFairDeliveryRadius = true;
        }
        update();
      }
    } else {
      debugPrint('-------business');
      debugPrint('Customer ' + addressInfo.lat.toString());
      debugPrint('Customer ' + addressInfo.lng.toString());
      debugPrint('Shop ' + salonInfo.lat.toString());
      debugPrint('Shop ' + salonInfo.lng.toString());
      debugPrint('-------');
      if (addressInfo.lat != null &&
          addressInfo.lng != null &&
          salonInfo.lat != null &&
          salonInfo.lng != null) {
        debugPrint('have address');
        double storeDistance = 0.0;
        double totalMeters = 0.0;
        storeDistance = Geolocator.distanceBetween(
          double.tryParse(addressInfo.lat.toString()) ?? 0.0,
          double.tryParse(addressInfo.lng.toString()) ?? 0.0,
          double.tryParse(salonInfo.lat.toString()) ?? 0.0,
          double.tryParse(salonInfo.lng.toString()) ?? 0.0,
        );
        totalMeters = totalMeters + storeDistance;
        distance = double.parse((storeDistance / 1000).toStringAsFixed(2));
        debugPrint('distance ' + distance.toString());
        debugPrint(
            'allowed distance ' + parser.getAllowedDeliveryRadius().toString());

        if (distance > parser.getAllowedDeliveryRadius()) {
          haveFairDeliveryRadius = false;
          showToast(
              '${'Sorry we deliver the order near to'.tr} ${parser.getAllowedDeliveryRadius()}KM');
        } else {
          _deliveryPrice = Get.find<ProductCartController>().displayDelivery;
          haveFairDeliveryRadius = true;
        }
        update();
      }
    }
    calculateAllCharge();
  }

  Future<void> getSavedAddress() async {
    var param = {"id": parser.getUID()};
    Response response = await parser.getSavedAddress(param);
    update();
    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
      if (myMap['data'] != null && myMap['data'] != '') {
        var address = myMap['data'];
        _addressList = [];
        _addressInfo = AddressModel();
        address.forEach((add) {
          AddressModel adds = AddressModel.fromJson(add);
          _addressList.add(adds);
        });
        if (_addressList.isNotEmpty) {
          haveAddress = true;
          _addressInfo = _addressList[0];
          selectedAddressId = _addressInfo.id.toString();
          calculateDistance();
        } else {
          haveAddress = false;
        }
        debugPrint(addressList.length.toString());
      }
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  Future<void> getPaymentMethods() async {
    paymentAPICalled = false;
    update();
    final country = await parser.fetchByCountry();
    paymentAPICalled = true;
    if (country != null && country.methods.isNotEmpty) {
      _applyCountryMethods(country);
      update();
      return;
    }

    Response response = await parser.getPayments();
    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
      final parsed = CountryPaymentData.tryParse(response.body);
      if (parsed != null && parsed.methods.isNotEmpty) {
        _applyCountryMethods(parsed);
      } else {
        var payment = myMap['data'];
        _paymentList = [];
        if (payment is List) {
          for (final pay in payment) {
            if (pay is! Map) continue;
            final pays =
                PaymentModel.fromJson(Map<String, dynamic>.from(pay));
            if ((pays.status ?? 1) == 1) {
              _paymentList.add(pays);
            }
          }
        }
        if (myMap['cod_enabled'] != null) {
          codEnabled = myMap['cod_enabled'] == true ||
              myMap['cod_enabled'].toString() == '1';
        }
        if (myMap['online_enabled'] != null) {
          onlineEnabled = myMap['online_enabled'] == true ||
              myMap['online_enabled'].toString() == '1';
        }
        _paymentList.removeWhere((m) => m.isCod && !codEnabled);
        _paymentList.removeWhere((m) => m.isOnline && !onlineEnabled);
        paymentId = CountryPaymentApi.pickDefault(
          methods: _paymentList,
          preferred: paymentId,
        );
        _syncPayMethodName();
      }
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  void _applyCountryMethods(CountryPaymentData data) {
    codEnabled = data.codEnabled;
    onlineEnabled = data.onlineEnabled;
    _paymentList = List<PaymentModel>.from(data.methods);
    if (!codEnabled) {
      _paymentList.removeWhere((m) => m.isCod);
    }
    if (!onlineEnabled) {
      _paymentList.removeWhere((m) => m.isOnline);
    }
    paymentId = CountryPaymentApi.pickDefault(
      methods: _paymentList,
      preferred: data.defaultPayMethod,
    );
    _syncPayMethodName();
  }

  PaymentModel? get _selectedMethod {
    for (final m in _paymentList) {
      if (m.id == paymentId) return m;
    }
    return null;
  }

  bool get isCodSelected => _selectedMethod?.isCod ?? paymentId == 1;

  void _syncPayMethodName() {
    final method = _selectedMethod;
    if (method == null) {
      payMethodName = '';
      return;
    }
    payMethodName = method.isCod
        ? 'cod'
        : (method.name ?? 'online').toLowerCase().replaceAll(' ', '');
  }

  // void onCoupon(String offerId, String offerName) {
  //   Get.delete<CouponController>(force: true);
  //   Get.toNamed(AppRouter.getCouponRoutes(), arguments: [
  //     'product',
  //     offerId,
  //     offerName,
  //     Get.find<ProductCartController>().savedInCart[0].freelacerId.toString()
  //   ]);
  // }

  Future<void> onCoupon(
      String offerId, String offerName, String cartValue) async {
    if (isWalletChecked) {
      final allow = await DiscountRules.confirmOnlyOne(useRewards: false);
      if (!allow) return;
      isWalletChecked = false;
      walletDiscount = 0;
      update();
    }
    Get.delete<CouponController>(force: true);
    Get.toNamed(AppRouter.getCouponRoutes(), arguments: [
      'product',
      offerId,
      offerName,
      Get.find<ProductCartController>().savedInCart[0].freelacerId.toString(),
      cartValue
    ]);
  }

  Future<void> updateWalletChecked(bool status) async {
    if (status && hasCoupon) {
      final allow = await DiscountRules.confirmOnlyOne(useRewards: true);
      if (!allow) {
        update();
        return;
      }
      _clearCoupon();
    }
    isWalletChecked = status;
    calculateAllCharge();
    update();
  }

  void _clearCoupon() {
    _selectedCoupon = CouponsModel();
    offerId = '';
    offerName = '';
    affiliateCode = '';
    _discount = 0;
  }

  void applyAffiliateCode(String code) {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return;
    _selectedCoupon = CouponsModel();
    offerId = '';
    offerName = trimmed;
    affiliateCode = trimmed;
    _discount = 0;
    calculateAllCharge();
    update();
  }

  Future<void> onSaveCoupon(CouponsModel offer, {bool ask = true}) async {
    final applying =
        (offer.code ?? '').trim().isNotEmpty || (offer.id ?? 0) > 0;
    if (applying && isWalletChecked) {
      if (ask) {
        final allow = await DiscountRules.confirmOnlyOne(useRewards: false);
        if (!allow) return;
      }
      isWalletChecked = false;
      walletDiscount = 0;
    }
    _selectedCoupon = offer;
    offerId = offer.id.toString();
    offerName = offer.name.toString();
    affiliateCode = '';
    update();
    if (Get.isRegistered<ProductCartController>()) {
      await Get.find<ProductCartController>().refreshQuote();
      _deliveryPrice = Get.find<ProductCartController>().displayDelivery;
    }
    calculateAllCharge();
    if (applying && Get.isRegistered<ProductCartController>()) {
      final priced = DiscountRules.couponOff(
        type: offer.type ?? 1,
        value: offer.discount ?? 0,
        upto: offer.upto ?? 0,
        base: Get.find<ProductCartController>().totalPrice,
      );
      if (priced.capped) {
        showToast('Maximum discount is 50%.'.tr);
      }
    }
  }

  void calculateAllCharge() {
    _discount = _couponDiscountAmount();
    if (_discount > 0) {
      isWalletChecked = false;
      walletDiscount = 0;
    } else {
      final cart = Get.find<ProductCartController>();
      walletDiscount = isWalletChecked
          ? DiscountRules.cap(balance, cart.totalPrice)
          : 0;
    }
    refreshPricingFromApi();
  }

  double _couponDiscountAmount() {
    if (!Get.isRegistered<ProductCartController>()) return 0;
    final cart = Get.find<ProductCartController>();
    return DiscountRules.couponOff(
      type: _selectedCoupon.type ?? 1,
      value: _selectedCoupon.discount ?? 0,
      upto: _selectedCoupon.upto ?? 0,
      base: cart.totalPrice,
    ).amount;
  }

  Future<void> refreshPricingFromApi() async {
    final cart = Get.find<ProductCartController>();
    if (cart.hasCartQuote) {
      taxAmount = cart.displayGst;
      taxableValue = cart.displayTaxable;
      taxInclusive = true;
      _deliveryPrice = cart.displayDelivery;
      var pay = cart.displayTotal;
      if (!isWalletChecked) {
        pay -= discount;
      } else if (pay <= walletDiscount) {
        walletDiscount = pay;
        pay = 0;
      } else {
        pay -= walletDiscount;
      }
      if (pay < 0) pay = 0;
      _grandTotal = double.parse(pay.toStringAsFixed(2));
      orderFields = null;
      update();
      return;
    }
    if (!Get.isRegistered<PricingParser>()) {
      _applyLocalPricingFallback();
      update();
      return;
    }

    final useWallet = isWalletChecked && _discount <= 0;
    final result = await Get.find<PricingParser>().calculateProductOrder(
      itemsAmount: Get.find<ProductCartController>().totalPrice,
      discount: useWallet ? 0 : discount,
      deliveryCharge: deliveryPrice,
      walletAmount: useWallet ? walletDiscount : 0,
    );

    if (result.success && result.data != null) {
      final data = result.data!;
      final cart = Get.find<ProductCartController>();
      if (cart.taxAmount > 0) {
        taxAmount = cart.taxAmount;
        taxableValue = cart.taxableValue;
        taxInclusive = true;
      } else {
        taxAmount = data.tax;
        taxableValue = data.taxableValue;
        taxInclusive = data.taxInclusive;
      }
      orderFields = data.orderFields;
      final pay = _localPayAmount();
      if (cart.taxAmount > 0 && (data.grandTotal - pay).abs() > 1) {
        _grandTotal = pay;
      } else {
        _grandTotal = data.grandTotal;
      }
    } else {
      _applyLocalPricingFallback();
    }
    update();
  }

  void _applyLocalPricingFallback() {
    _grandTotal = _localPayAmount();
    final cart = Get.find<ProductCartController>();
    taxAmount = cart.taxAmount;
    taxableValue = cart.taxableValue > 0 ? cart.taxableValue : _grandTotal;
    orderFields = null;
  }

  double _localPayAmount() {
    double totalPrice =
        Get.find<ProductCartController>().totalPrice + deliveryPrice;

    if (!isWalletChecked) {
      totalPrice -= discount;
    } else if (totalPrice <= walletDiscount) {
      walletDiscount = totalPrice;
      totalPrice = 0;
    } else {
      totalPrice -= walletDiscount;
    }
    return double.parse(totalPrice.clamp(0, double.infinity).toStringAsFixed(2));
  }

  void updateStatus() {
    update();
  }

  void onBack() {
    var context = Get.context as BuildContext;
    Navigator.of(context).pop(true);
  }

  void selectPaymentMethod(int id) {
    PaymentModel? method;
    for (final m in _paymentList) {
      if (m.id == id) method = m;
    }
    if (method == null) return;
    paymentId = id;
    _syncPayMethodName();
    update();
  }

  void onPayment() {
    if (paymentId == 0) {
      showToast('Please select payment method'.tr);
      return;
    }

    Get.defaultDialog(
      title: '',
      contentPadding: const EdgeInsets.all(20),
      content: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            'assets/images/question-mark.png',
            fit: BoxFit.cover,
            height: 80,
            width: 80,
          ),
          const SizedBox(
            height: 20,
          ),
          Text(
            'Are you sure'.tr,
            style: const TextStyle(fontSize: 24, fontFamily: 'semi-bold'),
          ),
          const SizedBox(
            height: 10,
          ),
          Text('Your are going to place an order\nDo you want to continue?'.tr),
          const SizedBox(
            height: 20,
          ),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    var context = Get.context as BuildContext;
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    foregroundColor: ThemeProvider.whiteColor,
                    backgroundColor: ThemeProvider.greyColor,
                    minimumSize: const Size.fromHeight(35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  child: Text(
                    'Cancel'.tr,
                    style: const TextStyle(
                      color: ThemeProvider.whiteColor,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(
                width: 10,
              ),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    var context = Get.context as BuildContext;
                    Navigator.pop(context);
                    onCheckout();
                  },
                  style: ElevatedButton.styleFrom(
                    foregroundColor: ThemeProvider.whiteColor,
                    backgroundColor: ThemeProvider.appColor,
                    minimumSize: const Size.fromHeight(35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  child: Text(
                    'Book'.tr,
                    style: const TextStyle(
                      color: ThemeProvider.whiteColor,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          )
        ],
      ),
    );
  }

  void onCheckout() {
    if (isCodSelected) {
      if (!codEnabled) {
        showToast('Cash on delivery is not available.'.tr);
        return;
      }
      createOrder();
      return;
    }
    if (!onlineEnabled) {
      showToast('Online payment is not available.'.tr);
      return;
    }
    // razorpay - native SDK
      final int amountInPaise =
          double.parse((grandTotal * 100).toStringAsFixed(0)).toInt();
      final options = {
        'key': Environments.razorpayKey,
        'amount': amountInPaise,
        'name': 'PapaBear',
        'description': 'Product Order',
        'image':
            'https://papa-bear.blr1.cdn.digitaloceanspaces.com/papalogo.png',
        'prefill': {
          'contact': parser.getPhone(),
          'email': parser.getEmail(),
          'name': parser.getName(),
        },
        'theme': {'color': '#8C57EE'},
        'retry': {'enabled': false},
        'send_sms_hash': true,
        'remember_customer': false,
      };

      Get.dialog(
          SimpleDialog(
            children: [
              Row(
                children: [
                  const SizedBox(width: 30),
                  const CircularProgressIndicator(
                      color: ThemeProvider.appColor),
                  const SizedBox(width: 30),
                  SizedBox(
                      child: Text('Opening Payment...'.tr,
                          style: const TextStyle(fontFamily: 'bold'))),
                ],
              )
            ],
          ),
          barrierDismissible: false);

      Future.delayed(const Duration(milliseconds: 400), () {
        _closePaymentDialog();
        try {
          _razorpay.open(options);
        } catch (e) {
          debugPrint('Razorpay open error: $e');
          _closePaymentDialog();
          showToast('Could not open payment screen.');
        }
      });
  }

  Future<void> createOrder({String? transactionId}) async {
    await refreshPricingFromApi();
    Get.dialog(
      SimpleDialog(
        children: [
          Row(
            children: [
              const SizedBox(
                width: 30,
              ),
              const CircularProgressIndicator(
                color: ThemeProvider.appColor,
              ),
              const SizedBox(
                width: 30,
              ),
              SizedBox(
                  child: Text(
                "Please wait".tr,
                style: const TextStyle(fontFamily: 'bold'),
              )),
            ],
          )
        ],
      ),
      barrierDismissible: false,
    );

    final cart = Get.find<ProductCartController>();
    final orderTotal = orderFields?.total ?? cart.totalPrice;
    final orderTax = orderFields?.tax ?? taxAmount;
    final orderGrandTotal = orderFields?.grandTotal ?? grandTotal;

    var param = {
      "uid": parser.getUID(),
      "freelancer_id": ownerType == 'individual'
          ? cart.savedInCart[0].freelacerId
          : 0,
      "salon_id": ownerType == 'salon'
          ? cart.savedInCart[0].freelacerId
          : 0,
      "date_time": Jiffy.now().format(pattern: 'yyyy-MM-dd'),
      "paid_method": paymentId,
      "order_to": "home",
      "orders": jsonEncode(cart.savedInCart),
      "notes": notesEditor.text.isNotEmpty ? notesEditor.text : 'NA',
      "address": jsonEncode(addressInfo),
      "total": orderTotal,
      "tax": orderTax,
      "grand_total": orderGrandTotal,
      "discount": discount,
      "driver_id": 0,
      "delivery_charge": cart.displayDelivery,
      'wallet_used': isWalletChecked == true && walletDiscount > 0 ? 1 : 0,
      'wallet_price':
          isWalletChecked == true && walletDiscount > 0 ? walletDiscount : 0,
      "coupon_id": affiliateCode.isNotEmpty
          ? 0
          : (selectedCoupon.code != null ? selectedCoupon.id : 0),
      "coupon_code": affiliateCode.isNotEmpty
          ? affiliateCode
          : (selectedCoupon.code != null ? jsonEncode(selectedCoupon) : 'NA'),
      "extra": 'NA',
      "pay_key": transactionId ?? 'COD',
      "status": 0,
      "payStatus": 1,
    };

    debugPrint('Create Order Params: $param');
    var response = await parser.createAppoinments(param);
    Get.back();

    if (response.statusCode == 200) {
      final map = ApiBody.asMap(response.body);
      if (map?['success'] == false) {
        // e.g. "Your wallet balance is not enough..." (Spin & Win credit reset
        // or old balance on screen): show the server text and reload wallet.
        showToast(ApiBody.message(response) ?? 'Unable to place the order.');
        await getMyWalletAmount();
        calculateAllCharge();
        update();
        return;
      }
      debugPrint('Order Create Success: ${response.bodyString}');
      Get.defaultDialog(
        title: '',
        contentPadding: const EdgeInsets.all(20),
        content: SingleChildScrollView(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(100),
                  child: Image.asset(
                    'assets/images/sure.gif',
                    height: 60,
                    width: 60,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(
                height: 30,
              ),
              Text(
                'Thank You!'.tr,
                style: const TextStyle(fontFamily: 'bold', fontSize: 18),
              ),
              const SizedBox(
                height: 10,
              ),
              Text(
                'For Your Order'.tr,
                style: const TextStyle(fontFamily: 'semi-bold', fontSize: 16),
              ),
              const SizedBox(
                height: 20,
              ),
              Text(
                'We look forward to serving you!\nPlease check your email for the appointment/order details'
                    .tr,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(
                height: 50,
              ),
              ElevatedButton(
                onPressed: () {
                  backOrders();
                },
                style: ElevatedButton.styleFrom(
                  foregroundColor: ThemeProvider.whiteColor,
                  backgroundColor: ThemeProvider.pink,
                  minimumSize: const Size.fromHeight(45),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: Text(
                  'TRACK MY ORDER'.tr,
                  style: const TextStyle(
                    color: ThemeProvider.whiteColor,
                    fontSize: 14,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  backHome();
                },
                child: Text(
                  'BACK TO HOME'.tr,
                  style: const TextStyle(color: ThemeProvider.appColor),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      debugPrint(
          'Order Create Error: Status ${response.statusCode}, Body: ${response.bodyString}');
      ApiChecker.checkApi(response);
      showToast('Order creation failed. Please try again.');
    }
    update();
  }

  void backHome() {
    _clearPendingOfferCoupon();
    Get.find<ProductCartController>().clearCart();
    Get.find<TabsController>().updateTabId(0);
    Get.offAllNamed(AppRouter.getTabsBarRoute());
  }

  void backOrders() {
    _clearPendingOfferCoupon();
    Get.find<ProductCartController>().clearCart();
    Get.offAllNamed(AppRouter.getTabsBarRoute());
    Get.delete<ProductOrderController>(force: true);
    Get.toNamed(AppRouter.getProductOrder());
  }

  Future<void> verifyRazorpayPurchase(String payKey) async {
    // Bypassing server-side verification as requested by user
    createOrder(transactionId: payKey);
  }
}
