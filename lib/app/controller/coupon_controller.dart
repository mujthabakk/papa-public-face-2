import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/api/api_response.dart';
import 'package:salon_user/app/backend/api/handler.dart';
import 'package:salon_user/app/backend/models/coupons_model.dart';
import 'package:salon_user/app/backend/parse/affiliate_parse.dart';
import 'package:salon_user/app/backend/parse/coupon_parse.dart';
import 'package:salon_user/app/controller/individual_payment_controller.dart';
import 'package:salon_user/app/controller/payment_controller.dart';
import 'package:salon_user/app/controller/product_cart_controller.dart';
import 'package:salon_user/app/controller/product_payment_controller.dart';
import 'package:salon_user/app/controller/service_cart_controller.dart';
import 'package:salon_user/app/controller/services_controller.dart';
import 'package:salon_user/app/controller/specialist_controller.dart';
import 'package:salon_user/app/helper/locale_helper.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/toast.dart';
import 'package:intl/intl.dart';

class CouponController extends GetxController implements GetxService {
  final CouponParser parser;

  String selectedCouponCode = '';
  bool apiCalled = false;
  String action = 'service';
  int? focusOfferId;
  bool singleOffer = false;
  CouponsModel? seedOffer;

  List<CouponsModel> _couponList = <CouponsModel>[];
  List<CouponsModel> get couponList => _couponList;
  CouponController({required this.parser});

  String uid = '';
  double? cartValue = 0.0;

  @override
  void onInit() {
    super.onInit();
    final args = Get.arguments;
    if (args is Map) {
      action = 'browse';
      focusOfferId = int.tryParse('${args['offerId'] ?? ''}');
      singleOffer = args['single'] == true;
      if (args['seed'] is CouponsModel) {
        seedOffer = args['seed'] as CouponsModel;
      }
    } else if (args is List && args.isNotEmpty) {
      if (args[0] == 'product') {
        action = 'product';
      } else if (args[0] == 'individual-service') {
        action = 'individual-service';
      } else {
        action = 'service';
      }
      if (args.length > 3) {
        uid = args[3].toString();
      }
      if (args.length > 4) {
        cartValue = double.tryParse(args[4].toString()) ?? 0.0;
      }
    } else {
      action = 'browse';
    }
    getCoupons();
  }

  Future<void> getCoupons() async {
    final publicCall = action == 'browse'
        ? parser.getAllOffers(includeUid: false)
        : parser.getCouponCodes();
    final uidCall = (action == 'browse' && parser.hasUid)
        ? parser.getAllOffers(includeUid: true)
        : null;
    final response = await publicCall;
    apiCalled = true;
    _couponList = [];

    const offerKeys = [
      'offers',
      'coupons',
      'data',
      'items',
      'result',
      'list',
    ];
    final uidOffers = <CouponsModel>[];
    if (uidCall != null) {
      uidOffers.addAll(parser.parseOffers((await uidCall).body));
    }

    final body = ApiBody.asList(response.body, keys: offerKeys);
    if (response.statusCode == 200 || body.isNotEmpty) {
      final now = DateTime.now();
      final currentDate = DateTime(now.year, now.month, now.day);

      for (final element in body) {
        try {
          final data = CouponsModel.tryParse(element);
          if (data == null) continue;

          final isActive = (data.status ?? 1) == 1;
          final isNotMaxUsageExceeded = data.maxUsageExceeded != true;
          final isNotExpired = _isNotExpired(data.expire, currentDate);

          if (action == 'browse') {
            if (isActive && isNotExpired) {
              _overlayUidEligibility(data, uidOffers);
              _couponList.add(data);
            }
            continue;
          }

          final isValidForFreelancer = uid.isEmpty || _matchesSalon(data, uid);

          if (isNotExpired &&
              isValidForFreelancer &&
              isNotMaxUsageExceeded &&
              isActive) {
            _couponList.add(data);
          }
        } catch (e) {
          debugPrint('Skip offer parse: $e');
        }
      }

      _couponList.sort((a, b) {
        if (a.discount != null && b.discount != null) {
          return b.discount!.compareTo(a.discount!);
        }
        return 0;
      });

      if (focusOfferId != null && focusOfferId! > 0) {
        if (singleOffer) {
          _couponList = _couponList
              .where((c) => _isSameShopOffer(c, focusOfferId, seedOffer))
              .toList();
          if (_couponList.isEmpty && seedOffer != null) {
            _couponList = [seedOffer!];
          }
          if (_couponList.isNotEmpty) {
            selectedCouponCode = (_couponList.first.id ?? focusOfferId).toString();
          }
        } else {
          final idx =
              _couponList.indexWhere((c) => (c.id ?? 0) == focusOfferId);
          if (idx > 0) {
            final focused = _couponList.removeAt(idx);
            _couponList.insert(0, focused);
          }
          if (idx >= 0) {
            selectedCouponCode = focusOfferId.toString();
          }
        }
      }
    } else {
      ApiChecker.checkApi(response);
    }
    _preselectPendingCoupon();
    update();
  }

  bool _isSameShopOffer(
    CouponsModel coupon,
    int? offerId,
    CouponsModel? seed,
  ) {
    if (offerId != null && offerId > 0 && (coupon.id ?? 0) == offerId) {
      return true;
    }
    if (seed == null) return false;
    if ((seed.code ?? '').isNotEmpty &&
        CouponsModel.matchesCode(coupon, seed.code!)) {
      return true;
    }
    return false;
  }

  void _overlayUidEligibility(
      CouponsModel offer, List<CouponsModel> uidOffers) {
    if (uidOffers.isEmpty) return;
    CouponsModel? match;
    for (final item in uidOffers) {
      if ((offer.id ?? 0) > 0 && item.id == offer.id) {
        match = item;
        break;
      }
      if ((offer.code ?? '').isNotEmpty &&
          CouponsModel.matchesCode(item, offer.code!)) {
        match = item;
        break;
      }
    }
    if (match != null) {
      offer.applyEligibilityFrom(match);
      return;
    }
    if (offer.isFirstTimeUserOffer && parser.hasUid && offer.canApply) {
      offer.canApply = false;
    }
  }

  bool _matchesSalon(CouponsModel data, String uid) {
    final freelancer = (data.freelancerIds ?? '').trim();
    final partners = (data.partnerIds ?? '').trim();
    if (freelancer.isEmpty && partners.isEmpty) return true;
    if (freelancer.toUpperCase() == 'ALL' || partners.toUpperCase() == 'ALL') {
      return true;
    }
    final ids = <String>{
      ...freelancer.split(','),
      ...partners.split(','),
    }.map((e) => e.trim()).where((e) => e.isNotEmpty);
    return ids.contains(uid);
  }

  bool _isNotExpired(String? expire, DateTime currentDate) {
    if (expire == null || expire.isEmpty) return true;
    try {
      final expiryDate = DateFormat('yyyy-MM-dd').parse(expire);
      final end = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
      return !end.isBefore(currentDate);
    } catch (_) {
      return true;
    }
  }

  void openPartner(OfferPartnerModel partner, {List<int> serviceIds = const []}) {
    final id = partner.id ?? 0;
    if (id <= 0) return;
    // Prefer the services this partner joined the campaign with.
    if (partner.serviceIds.isNotEmpty) serviceIds = partner.serviceIds;
    if ((partner.type ?? '').toLowerCase() == 'individual') {
      Get.delete<SpecialistController>(force: true);
      Get.toNamed(AppRouter.getSpecialistRoutes(),
          arguments: [id, 0, serviceIds]);
      return;
    }
    Get.delete<ServicesController>(force: true);
    Get.toNamed(AppRouter.getServicesRoutes(), arguments: [id, 0, serviceIds]);
  }

  List<OfferPartnerModel> _bookablePartners(CouponsModel coupon) {
    if (coupon.partners.isNotEmpty) return coupon.partners;
    if ((coupon.partner?.id ?? 0) > 0) return [coupon.partner!];
    final ids = coupon.partnerIds ?? '';
    if (ids.isEmpty || ids.toUpperCase() == 'ALL') return [];
    return ids
        .split(',')
        .map((raw) => int.tryParse(raw.trim()) ?? 0)
        .where((id) => id > 0)
        .map((id) => OfferPartnerModel(id: id, type: 'salon'))
        .toList();
  }

  bool canUseOffer(CouponsModel coupon) {
    if (CouponParser.presentOffer(coupon)) return false;
    return true;
  }

  /// Coupon the user picked from an offer (or already applied at checkout).
  CouponsModel get pendingCoupon => Get.isRegistered<ServiceCartController>()
      ? Get.find<ServiceCartController>().selectedCoupon
      : CouponsModel();

  void _preselectPendingCoupon() {
    if (action == 'browse' || selectedCouponCode.isNotEmpty) return;
    final id = pendingCoupon.id ?? 0;
    if (id > 0 && _couponList.any((c) => c.id == id)) {
      selectedCouponCode = id.toString();
    }
  }

  /// APPLY on a coupon card.
  /// Checkout: applies it straight away and returns to checkout.
  /// Offers page: remembers it so checkout applies it automatically.
  Future<void> applyFromCard(CouponsModel coupon) async {
    final id = coupon.id;
    if (id == null) return;
    if (action == 'browse') {
      if (!canUseOffer(coupon)) return;
      if (Get.isRegistered<ServiceCartController>()) {
        Get.find<ServiceCartController>().onSaveCoupon(coupon);
      }
      selectedCouponCode = id.toString();
      update();
      showToast('${coupon.code ?? 'Coupon'} ${'will be applied at checkout'.tr}');
      if (coupon.canBook) bookOffer(coupon);
      return;
    }
    selectedCouponCode = '';
    saveCoupon(id);
    if (selectedCouponCode == id.toString()) {
      await onSaveCoupon();
    }
  }

  void bookOffer(CouponsModel coupon) {
    if (!canUseOffer(coupon)) return;
    if (!coupon.canBook) return;
    Get.find<ServiceCartController>().onSaveCoupon(coupon);
    final partners = _bookablePartners(coupon);
    final serviceIds = coupon.bookableServiceIds;
    if (partners.isEmpty) return;
    if (partners.length == 1) {
      openPartner(partners.first, serviceIds: serviceIds);
      return;
    }
    Get.bottomSheet(
      // Colour on the sheet's own Material so ListTile ink stays visible.
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Book Now',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFF2D338),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Choose a partner',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              ...partners.map(
                (partner) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    partner.displayName.isEmpty
                        ? 'Partner'
                        : partner.displayName,
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    (partner.type ?? 'salon').toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      letterSpacing: 0.6,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right,
                      color: Color(0xFFF2D338)),
                  onTap: () {
                    Get.back();
                    openPartner(partner, serviceIds: serviceIds);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void saveCoupon(int id) {
    String selectedCouponCodeTemp = id.toString();
    CouponsModel savedCoupon = CouponsModel();
    if (action == 'service') {
      if (selectedCouponCodeTemp != '') {
        savedCoupon = _couponList.firstWhere(
            (element) => element.id.toString() == selectedCouponCodeTemp);
      }
    } else if (action == 'product') {
      if (selectedCouponCodeTemp != '') {
        savedCoupon = _couponList.firstWhere(
            (element) => element.id.toString() == selectedCouponCodeTemp);
      }
    } else {
      if (selectedCouponCodeTemp != '') {
        savedCoupon = _couponList.firstWhere(
            (element) => element.id.toString() == selectedCouponCodeTemp);
      }
    }
    if ((cartValue ?? 0) < (savedCoupon.minCartValue ?? 0)) {
      Get.snackbar(
        '', // Empty title as we'll use messageText
        '',
        titleText: Container(), // Hide default title
        messageText: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with icon and title
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.block,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Coupon Cannot Be Applied',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Current vs Required comparison
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Current Cart Value:',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          AppCurrency.format(cartValue),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Minimum Required:',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          AppCurrency.format(savedCoupon.minCartValue),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Amount needed
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: Colors.orange.withOpacity(0.4),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.add_shopping_cart,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Add ${AppCurrency.format((savedCoupon.minCartValue ?? 0) - (cartValue ?? 0))} more to apply this coupon',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[400]!.withOpacity(0.95),
        borderRadius: 16,
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        duration: const Duration(seconds: 4),
        isDismissible: true,
        dismissDirection: DismissDirection.horizontal,
        forwardAnimationCurve: Curves.easeOutBack,
        reverseAnimationCurve: Curves.easeInBack,
        animationDuration: const Duration(milliseconds: 600),
        boxShadows: [
          BoxShadow(
            color: Colors.red.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
            spreadRadius: 2,
          ),
        ],
      );
      return;
    }
    selectedCouponCode = id.toString();
    update();
  }

  Future<void> applyCouponByCode(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      showToast('Please enter a coupon code.');
      return;
    }
    final validated = await parser.validateApply(code: trimmed);
    if (CouponParser.presentGate(validated)) return;
    CouponsModel? matched;
    for (final coupon in _couponList) {
      final couponCode = (coupon.code ?? '').trim().toLowerCase();
      final couponName = (coupon.name ?? '').trim().toLowerCase();
      if (couponCode == trimmed.toLowerCase() ||
          couponName == trimmed.toLowerCase()) {
        matched = coupon;
        break;
      }
    }
    if (matched == null) {
      if (action == 'product' && await _applyAffiliateCode(trimmed)) return;
      showToast(validated.message.isNotEmpty
          ? validated.message
          : 'Invalid coupon code.');
      return;
    }
    if (!canUseOffer(matched)) return;
    if (cartValue != null && cartValue! > 0 && cartValue! < (matched.minCartValue ?? 0)) {
      showToast(
          'Minimum cart value is ${AppCurrency.format(matched.minCartValue)}.');
      return;
    }
    selectedCouponCode = matched.id.toString();
    update();
    await onSaveCoupon();
  }

  Future<bool> _applyAffiliateCode(String code) async {
    if (!Get.isRegistered<AffiliateParser>() ||
        !Get.isRegistered<ProductCartController>() ||
        !Get.isRegistered<ProductPaymentController>()) {
      return false;
    }
    final cart = Get.find<ProductCartController>();
    final ids = cart.savedInCart
        .map((item) => item.id ?? 0)
        .where((id) => id > 0)
        .toList();
    final result = await Get.find<AffiliateParser>().validateCoupon(
      code: code,
      productIds: ids,
      total: cart.totalPrice,
    );
    if (!result.ok) {
      if (result.message.isNotEmpty) showToast(result.message);
      return result.message.isNotEmpty;
    }
    Get.find<ProductPaymentController>().applyAffiliateCode(result.code);
    successToast(result.message.isEmpty
        ? 'Affiliate code applied'.tr
        : result.message);
    Get.back();
    return true;
  }

  Future<void> onSaveCoupon() async {
    if (action == 'browse') {
      Get.back();
      return;
    }
    if (selectedCouponCode.isEmpty) {
      showToast('Please select or enter a coupon code.');
      return;
    }
    CouponsModel savedCoupon;
    try {
      savedCoupon = _couponList.firstWhere(
          (element) => element.id.toString() == selectedCouponCode);
    } catch (_) {
      showToast('Please select or enter a coupon code.');
      return;
    }
    if (!canUseOffer(savedCoupon)) return;
    final validated = await parser.validateApply(
      code: savedCoupon.code,
      id: savedCoupon.id,
    );
    if (CouponParser.presentGate(validated)) return;
    if (validated.message.isNotEmpty) {
      showToast(validated.message);
    }

    if (Get.isRegistered<ServiceCartController>()) {
      Get.find<ServiceCartController>().onSaveCoupon(savedCoupon);
    }

    if (action == 'service') {
      if (Get.isRegistered<PaymentController>()) {
        Get.find<PaymentController>().onSaveCoupon(savedCoupon);
      }
      onBack();
    } else if (action == 'product') {
      if (Get.isRegistered<ProductPaymentController>()) {
        Get.find<ProductPaymentController>().onSaveCoupon(savedCoupon);
      }
      onProductBack();
    } else {
      if (Get.isRegistered<IndividualPaymentController>()) {
        Get.find<IndividualPaymentController>().onSaveCoupon(savedCoupon);
      }
      onIndividualBack();
    }
  }

  void onIndividualBack() {
    if (Get.isRegistered<IndividualPaymentController>()) {
      Get.find<IndividualPaymentController>().update();
    }
    Get.back(result: true);
  }

  void onBack() {
    if (action == 'browse') {
      Get.back();
      return;
    }
    if (Get.isRegistered<PaymentController>()) {
      Get.find<PaymentController>().update();
    }
    Get.back(result: true);
  }

  void onProductBack() {
    if (Get.isRegistered<ProductPaymentController>()) {
      Get.find<ProductPaymentController>().update();
    }
    Get.back(result: true);
  }
}
