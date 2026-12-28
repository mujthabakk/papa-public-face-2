import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/models/coupons_model.dart';
import 'package:salon_user/app/controller/cart_controller.dart';
import 'package:salon_user/app/controller/coupon_controller.dart';
import 'package:salon_user/app/controller/service_cart_controller.dart';
import 'package:salon_user/app/helper/discount_rules.dart';
import 'package:salon_user/app/controller/product_cart_controller.dart';
import 'package:salon_user/app/controller/tabs_controller.dart';
import 'package:salon_user/app/env.dart';
import 'package:salon_user/app/helper/desktop.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/theme.dart';
import 'package:salon_user/app/util/toast.dart';
import 'package:salon_user/app/view/widgets/elite_ui.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({Key? key}) : super(key: key);

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  /// Coupon applied from the Offers page, if it can be used on products.
  /// Service-only offers are ignored here, same as checkout.
  CouponsModel? _productCoupon() {
    if (!Get.isRegistered<ServiceCartController>()) return null;
    final c = Get.find<ServiceCartController>().selectedCoupon;
    final hasCoupon = (c.code ?? '').isNotEmpty || (c.id ?? 0) > 0;
    final serviceOnly =
        c.services.isNotEmpty || (c.serviceIds ?? '').trim().isNotEmpty;
    return hasCoupon && !serviceOnly ? c : null;
  }

  double _couponDiscount(CouponsModel? coupon, double base) {
    if (coupon == null) return 0;
    return DiscountRules.couponOff(
      type: coupon.type ?? 1,
      value: coupon.discount ?? 0,
      upto: coupon.upto ?? 0,
      base: base,
    ).amount;
  }

  Future<void> _openCoupons() async {
    final cart = Get.find<ProductCartController>();
    if (cart.savedInCart.isEmpty) return;
    Get.delete<CouponController>(force: true);
    await Get.toNamed(AppRouter.getCouponRoutes(), arguments: [
      'product',
      '',
      '',
      cart.savedInCart.first.freelacerId.toString(),
      cart.totalPrice.toString(),
    ]);
    if (!mounted || !Get.isRegistered<ServiceCartController>()) return;
    final picked = Get.find<ServiceCartController>().selectedCoupon;
    final hasPicked = (picked.code ?? '').isNotEmpty || (picked.id ?? 0) > 0;
    if (hasPicked && _productCoupon() == null) {
      showToast('This coupon is only for services.'.tr);
      Get.find<ServiceCartController>().onSaveCoupon(CouponsModel());
    }
    setState(() {});
  }

  void _removeCoupon() {
    if (Get.isRegistered<ServiceCartController>()) {
      Get.find<ServiceCartController>().onSaveCoupon(CouponsModel());
    }
    setState(() {});
  }

  Widget _couponSection(
      CartController value, CouponsModel? coupon, double saved) {
    if (coupon == null) {
      return InkWell(
        onTap: _openCoupons,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            border:
                Border.all(color: ThemeProvider.gold.withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              const Icon(Icons.local_offer_outlined,
                  color: ThemeProvider.gold, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Apply Coupon'.tr,
                    style: ThemeProvider.sans(
                        size: 14,
                        weight: FontWeight.w700,
                        color: ThemeProvider.gold)),
              ),
              const Icon(Icons.chevron_right, color: ThemeProvider.gold),
            ],
          ),
        ),
      );
    }
    final code =
        (coupon.code ?? '').isNotEmpty ? coupon.code! : (coupon.name ?? '');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ThemeProvider.gold.withValues(alpha: 0.08),
        border: Border.all(color: ThemeProvider.gold.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: ThemeProvider.gold, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(code,
                    style: ThemeProvider.sans(
                        size: 14,
                        weight: FontWeight.w800,
                        color: ThemeProvider.gold,
                        letterSpacing: 0.8)),
                const SizedBox(height: 2),
                Text(
                  saved > 0
                      ? '${'You save'.tr} ${elitePrice(value.currencySide, value.currencySymbol, saved, digits: 2)}'
                      : 'Coupon applied'.tr,
                  style: ThemeProvider.sans(size: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _openCoupons,
            child: Text('CHANGE'.tr,
                style: ThemeProvider.sans(
                    size: 11,
                    weight: FontWeight.w700,
                    color: ThemeProvider.gold)),
          ),
          IconButton(
            onPressed: _removeCoupon,
            icon: const Icon(Icons.close, color: Colors.white54, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<CartController>(
      builder: (value) {
        final desktop = Desktop.of(context);
        return Scaffold(
          backgroundColor: ThemeProvider.backgroundColor,
          appBar: desktop
              ? null
              : EliteAppBar(
                  showBack: true,
                  title: 'My Cart'.tr,
                  onMore: _noop,
                ),
          body: value.savedInCart.isEmpty
              ? _empty()
              : desktop
                  ? WebInnerPage(
                      title: 'Cart Selection'.tr,
                      subtitle: 'Review your premium wellness curated list.'.tr,
                      main: Column(
                        children: List.generate(
                          value.savedInCart.length,
                          (i) => _item(value, i),
                        ),
                      ),
                      side: Column(
                        children: [
                          _summary(value),
                          const SizedBox(height: 12),
                          EliteGoldButton(
                            label: 'Proceed to Checkout  ›'.tr,
                            onTap: value.onCheckout,
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      padding: Desktop.pagePadding(context),
                      children: [
                        Text('Cart Selection'.tr,
                            style: ThemeProvider.serif(
                                size: 28, weight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(
                          'Review your premium wellness curated list.'.tr,
                          style: ThemeProvider.sans(
                              size: 13, color: ThemeProvider.greyColor),
                        ),
                        const SizedBox(height: 16),
                        ...List.generate(
                          value.savedInCart.length,
                          (i) => _item(value, i),
                        ),
                        _summary(value),
                      ],
                    ),
          bottomNavigationBar:
              value.savedInCart.isEmpty || desktop ? null : _bottom(value),
        );
      },
    );
  }

  static void _noop() {}

  Widget _empty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.shopping_bag_outlined,
              size: 56, color: ThemeProvider.gold),
          const SizedBox(height: 16),
          Text('Your cart is empty'.tr, style: ThemeProvider.serif(size: 22)),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: EliteGoldButton(
              label: 'Continue Shopping'.tr,
              onTap: _continueShopping,
            ),
          ),
        ],
      ),
    );
  }

  void _continueShopping() {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        decoration: const BoxDecoration(
          color: Color(0xFF1A1A1A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Continue Shopping'.tr,
                style: ThemeProvider.serif(size: 18, color: ThemeProvider.gold),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.storefront_outlined,
                    color: ThemeProvider.gold),
                title: Text('Products'.tr,
                    style: ThemeProvider.sans(size: 15, color: Colors.white)),
                trailing:
                    const Icon(Icons.chevron_right, color: ThemeProvider.gold),
                onTap: () {
                  Get.back();
                  Get.back();
                  Get.toNamed(AppRouter.getProductsRoutes());
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading:
                    const Icon(Icons.spa_outlined, color: ThemeProvider.gold),
                title: Text('Services'.tr,
                    style: ThemeProvider.sans(size: 15, color: Colors.white)),
                trailing:
                    const Icon(Icons.chevron_right, color: ThemeProvider.gold),
                onTap: () {
                  Get.back();
                  Get.back();
                  if (Get.isRegistered<TabsController>()) {
                    Get.find<TabsController>().updateTabId(3);
                  }
                  Get.offNamedUntil(
                    AppRouter.getTabsBarRoute(),
                    (route) => false,
                  );
                  Future.delayed(const Duration(milliseconds: 80), () {
                    if (Get.isRegistered<TabsController>()) {
                      Get.find<TabsController>().updateTabId(3);
                    }
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(CartController value, int index) {
    final item = value.savedInCart[index];
    return EliteCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              EliteNetworkImage(
                url: '${Environments.imageURL}${item.cover}',
                width: 78,
                height: 78,
                radius: BorderRadius.circular(10),
              ),
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  color: const Color(0xFF2A2A2A),
                  child: Text(
                    'PRODUCT'.tr,
                    style: ThemeProvider.sans(size: 8, letterSpacing: 0.6),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ThemeProvider.serif(size: 16),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => value.deleteProductFromCart(index),
                      child: const Icon(Icons.delete_outline,
                          size: 18, color: ThemeProvider.greyColor),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.descriptions ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ThemeProvider.sans(
                      size: 11, color: ThemeProvider.greyColor),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    EliteQtyStepper(
                      quantity: item.quantity,
                      onMinus: () => value.updateProductQuantityRemove(index),
                      onPlus: () => value.updateProductQuantity(index),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          elitePrice(value.currencySide, value.currencySymbol,
                              value.getFinalTotal(index),
                              digits: 2),
                          style: ThemeProvider.price(
                              size: 16,
                              weight: FontWeight.w700,
                              color: ThemeProvider.gold),
                        ),
                        if (item.stockMessage.isNotEmpty)
                          Text(
                            item.stockMessage,
                            style: ThemeProvider.sans(
                                size: 11, color: const Color(0xFFFF6B6B)),
                          ),
                        Text(
                          '${elitePrice(value.currencySide, value.currencySymbol, item.eachPrice, digits: 2)} ${'each'.tr}',
                          style: ThemeProvider.sans(
                              size: 10, color: ThemeProvider.greyColor),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(CartController value) {
    final productCart = Get.find<ProductCartController>();
    final remaining = (120 - productCart.totalPrice).clamp(0, 120);
    return EliteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'REDEEM COUPON'.tr,
            style: ThemeProvider.sans(
              size: 10,
              color: ThemeProvider.gold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          GetBuilder<ProductCartController>(
            builder: (productCart) {
              final coupon = _productCoupon();
              final saved = _couponDiscount(coupon, productCart.totalPrice);
              var total = productCart.displayTotal - saved;
              if (total < 0) total = 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _couponSection(value, coupon, saved),
                  const SizedBox(height: 16),
                  _bill(
                      'Original Amount'.tr,
                      elitePrice(value.currencySide, value.currencySymbol,
                          productCart.displayOriginal,
                          digits: 2)),
                  _bill(
                      'Taxable'.tr,
                      elitePrice(value.currencySide, value.currencySymbol,
                          productCart.displayTaxable,
                          digits: 2)),
                  _bill(
                      'GST'.tr,
                      elitePrice(value.currencySide, value.currencySymbol,
                          productCart.displayGst,
                          digits: 2)),
                  _bill(
                      'Delivery charge'.tr,
                      productCart.displayDelivery <= 0
                          ? 'Free delivery'.tr
                          : elitePrice(value.currencySide, value.currencySymbol,
                              productCart.displayDelivery,
                              digits: 2)),
                  if (saved > 0)
                    _bill(
                        '${'Coupon'.tr} (${coupon?.code ?? coupon?.name ?? ''})',
                        '- ${elitePrice(value.currencySide, value.currencySymbol, saved, digits: 2)}'),
                  const SizedBox(height: 10),
                  Text('TOTAL AMOUNT'.tr,
                      style: ThemeProvider.sans(
                          size: 10,
                          color: ThemeProvider.greyColor,
                          letterSpacing: 1)),
                  Row(
                    children: [
                      Text(
                        elitePrice(
                            value.currencySide, value.currencySymbol, total,
                            digits: 2),
                        style: ThemeProvider.price(
                            size: 28,
                            weight: FontWeight.w700,
                            color: ThemeProvider.gold),
                      ),
                      const SizedBox(width: 8),
                      const CircleAvatar(
                        radius: 10,
                        backgroundColor: ThemeProvider.gold,
                        child: Icon(Icons.check, size: 12, color: Colors.black),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF2A2A2A)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline,
                    color: ThemeProvider.gold, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style:
                          ThemeProvider.sans(size: 12, color: Colors.white70),
                      children: [
                        const TextSpan(text: 'Add '),
                        TextSpan(
                          text: elitePrice(value.currencySide,
                              value.currencySymbol, remaining,
                              digits: 2),
                          style: const TextStyle(color: ThemeProvider.gold),
                        ),
                        const TextSpan(
                            text: ' more to unlock Elite Concierge delivery.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bill(String label, String amount) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(label, style: ThemeProvider.sans(size: 13)),
          const Spacer(),
          Text(amount,
              style: ThemeProvider.price(size: 13, weight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _bottom(CartController value) {
    return Container(
      color: ThemeProvider.backgroundColor,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: value.onCheckout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: ThemeProvider.gold,
                  foregroundColor: Colors.black,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Proceed to Checkout'.tr,
                        style:
                            ThemeProvider.serif(size: 18, color: Colors.black)),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.credit_card,
                    size: 16, color: ThemeProvider.greyColor),
                SizedBox(width: 16),
                Icon(Icons.payments_outlined,
                    size: 16, color: ThemeProvider.greyColor),
                SizedBox(width: 16),
                Icon(Icons.account_balance_wallet_outlined,
                    size: 16, color: ThemeProvider.greyColor),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
