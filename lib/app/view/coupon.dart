import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:salon_user/app/backend/models/coupons_model.dart';
import 'package:salon_user/app/controller/coupon_controller.dart';
import 'package:salon_user/app/controller/wallet_controller.dart';
import 'package:salon_user/app/env.dart';
import 'package:salon_user/app/helper/desktop.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/theme.dart';
import 'package:salon_user/app/util/toast.dart';
import 'package:salon_user/app/view/widgets/elite_ui.dart';

class CouponScreen extends StatefulWidget {
  const CouponScreen({Key? key}) : super(key: key);

  @override
  State<CouponScreen> createState() => _CouponScreenState();
}

class _CouponScreenState extends State<CouponScreen> {
  final _manualCode = TextEditingController();

  @override
  void dispose() {
    _manualCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<CouponController>(
      builder: (value) {
        final desktop = Desktop.of(context);
        final title = value.action == 'browse'
            ? (value.singleOffer
                ? (value.seedOffer?.name ??
                    (value.couponList.isNotEmpty
                        ? value.couponList.first.name
                        : null) ??
                    'Offer Details')
                : 'Exclusive Offers')
            : 'Redeem Rewards';
        return Scaffold(
          backgroundColor: ThemeProvider.backgroundColor,
          appBar: desktop
              ? null
              : EliteAppBar(
            showBack: true,
            title: title,
            onMore: () {},
          ),
          body: value.apiCalled == false
              ? const Center(
                  child: CircularProgressIndicator(color: ThemeProvider.gold),
                )
              : ListView(
                  padding: desktop
                      ? const EdgeInsets.fromLTRB(120, 16, 120, 32)
                      : Desktop.pagePadding(context),
                  children: [
                    if (desktop) ...[
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => Get.back(),
                            icon: const Icon(Icons.arrow_back_ios_new,
                                color: ThemeProvider.gold, size: 18),
                          ),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ThemeProvider.serif(
                                  size: 28, weight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (Get.isRegistered<WalletController>())
                      EliteCard(
                        child: Column(
                          children: [
                            Text(
                              'AVAILABLE BALANCE'.tr,
                              style: ThemeProvider.sans(
                                size: 11,
                                weight: FontWeight.w700,
                                color: ThemeProvider.greyColor,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              elitePrice(
                                Get.find<WalletController>().currencySide,
                                Get.find<WalletController>().currencySymbol,
                                Get.find<WalletController>().amount,
                              ),
                              style: ThemeProvider.price(
                                  size: 32,
                                  weight: FontWeight.w700,
                                  color: ThemeProvider.gold),
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              onPressed: () {
                                Get.delete<WalletController>(force: true);
                                Get.toNamed(AppRouter.getWalletRoutes());
                              },
                              icon: const Icon(Icons.description_outlined,
                                  size: 16, color: Colors.white70),
                              label: Text(
                                'HISTORY'.tr,
                                style: ThemeProvider.sans(
                                  size: 11,
                                  weight: FontWeight.w700,
                                  color: ThemeProvider.gold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                    color: Color(0xFF3A3A3A)),
                                foregroundColor: ThemeProvider.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (Get.isRegistered<WalletController>())
                      const SizedBox(height: 16),
                    if (value.action != 'browse') ...[
                      TextField(
                        controller: _manualCode,
                        textCapitalization: TextCapitalization.characters,
                        style: ThemeProvider.sans(size: 13),
                        cursorColor: _ticketRed,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'Enter Coupon Code'.tr,
                          hintStyle: ThemeProvider.sans(
                            size: 13,
                            color: ThemeProvider.greyColor,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          suffixIcon: TextButton(
                            onPressed: () =>
                                value.applyCouponByCode(_manualCode.text),
                            child: Text('APPLY'.tr,
                              style: ThemeProvider.sans(
                                size: 12,
                                weight: FontWeight.w700,
                                color: _ticketRed,
                              ),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: Color(0xFF3A3A3A)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: _ticketRed),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (value.couponList.isEmpty)
                      const EliteApiUnavailable(
                        minHeight: 180,
                        title: 'No coupons available',
                        icon: Icons.local_offer_outlined,
                      )
                    else
                      ...value.couponList.map((c) => _couponCard(value, c)),
                  ],
                ),
          bottomNavigationBar: value.action == 'browse'
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: EliteGoldButton(
                      label: 'APPLY COUPON'.tr,
                      onTap: value.onSaveCoupon,
                    ),
                  ),
                ),
        );
      },
    );
  }

  static const Color _ticketRed = Color(0xFFE53935);
  static const Color _ticketRedDark = Color(0xFFB71C1C);

  Widget _couponCard(CouponController value, CouponsModel coupon) {
    final selected = value.action == 'browse'
        ? (coupon.id ?? 0) > 0 && value.pendingCoupon.id == coupon.id
        : value.selectedCouponCode == coupon.id.toString();
    final days = _daysLeft(coupon.expire);
    final used = coupon.alreadyUsed;
    final locked = !coupon.canApply && !used;
    final disabled = used || locked;
    final stripColor = disabled ? const Color(0xFF9E9E9E) : _ticketRed;
    final desc = (coupon.shortDescriptions ?? '').trim();
    final hasUpto = (coupon.upto ?? 0) > 0;
    final subtitle = hasUpto
        ? '${coupon.discountLabel} · Up to ${elitePrice('', '', coupon.upto)}'
        : coupon.discountLabel;
    final validity = days == null
        ? 'Valid on all days'
        : (days == 0 ? 'Expires today' : 'Valid for $days more days');

    return Opacity(
      opacity: used ? 0.55 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _ticketRed : Colors.transparent,
            width: 1.5,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ticketStrip(coupon.code ?? '', stripColor),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              coupon.name ?? 'Get ${coupon.discountLabel}',
                              style: ThemeProvider.sans(
                                size: 14,
                                weight: FontWeight.w700,
                                color: disabled
                                    ? const Color(0xFF9E9E9E)
                                    : const Color(0xFF1A1A1A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _applyButton(value, coupon, selected, disabled,
                              used ? 'USED' : (locked ? 'LOCKED' : null)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: ThemeProvider.sans(
                          size: 12,
                          weight: FontWeight.w700,
                          color: disabled
                              ? const Color(0xFF9E9E9E)
                              : _ticketRed,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const _DottedDivider(),
                      const SizedBox(height: 8),
                      Text(
                        validity,
                        style: ThemeProvider.sans(
                          size: 11,
                          weight: FontWeight.w600,
                          color: const Color(0xFF333333),
                        ),
                      ),
                      if (desc.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          desc,
                          style: ThemeProvider.sans(
                            size: 11,
                            color: const Color(0xFF555555),
                          ),
                        ),
                      ],
                      if (locked) ...[
                        const SizedBox(height: 4),
                        Text(
                          'For first-time users only'.tr,
                          style: ThemeProvider.sans(
                            size: 10,
                            color: const Color(0xFF9E9E9E),
                          ),
                        ),
                      ],
                      if (coupon.partners.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text('VALID AT'.tr,
                          style: ThemeProvider.sans(
                            size: 10,
                            weight: FontWeight.w700,
                            color: const Color(0xFF9E9E9E),
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...coupon.partners
                            .map((p) => _partnerCard(value, p)),
                      ],
                      if (coupon.services.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text('SERVICES'.tr,
                          style: ThemeProvider.sans(
                            size: 10,
                            weight: FontWeight.w700,
                            color: const Color(0xFF9E9E9E),
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 140,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: coupon.services.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (_, i) =>
                                _serviceCard(coupon.services[i]),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          InkWell(
                            onTap: () {
                              Clipboard.setData(
                                  ClipboardData(text: coupon.code ?? ''));
                              successToast('Code copied');
                            },
                            child: Text(
                              'Copy code'.tr,
                              style: ThemeProvider.sans(
                                size: 11,
                                weight: FontWeight.w600,
                                color: _ticketRed,
                              ).copyWith(
                                decoration: TextDecoration.underline,
                                decorationColor: _ticketRed,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (coupon.canBook)
                            InkWell(
                              onTap: () => value.bookOffer(coupon),
                              child: Text(
                                '${'Book now'.tr} ›',
                                style: ThemeProvider.sans(
                                  size: 11,
                                  weight: FontWeight.w700,
                                  color: _ticketRedDark,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ticketStrip(String code, Color color) {
    return Container(
      width: 44,
      color: color,
      child: Stack(
        children: [
          Center(
            child: RotatedBox(
              quarterTurns: 3,
              child: Text(
                code.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ThemeProvider.sans(
                  size: 13,
                  weight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
          // Ticket notches cut into the left edge.
          Positioned.fill(
            child: LayoutBuilder(
              builder: (_, c) {
                const notch = 12.0;
                final count = (c.maxHeight / 48).floor().clamp(2, 6);
                final gap = c.maxHeight / (count + 1);
                return Stack(
                  children: List.generate(count, (i) {
                    return Positioned(
                      left: -notch / 2,
                      top: gap * (i + 1) - notch / 2,
                      child: Container(
                        width: notch,
                        height: notch,
                        decoration: const BoxDecoration(
                          color: ThemeProvider.backgroundColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    );
                  }),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _applyButton(CouponController value, CouponsModel coupon,
      bool selected, bool disabled, String? disabledLabel) {
    final label = disabled
        ? disabledLabel!
        : (selected ? 'APPLIED' : 'APPLY');
    final bg = disabled
        ? const Color(0xFFE0E0E0)
        : (selected ? _ticketRed : _ticketRed.withOpacity(0.12));
    final fg = disabled
        ? const Color(0xFF9E9E9E)
        : (selected ? Colors.white : _ticketRed);
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: disabled ? null : () => value.applyFromCard(coupon),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label.tr,
          style: ThemeProvider.sans(
            size: 11,
            weight: FontWeight.w800,
            color: fg,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }

  Widget _partnerCard(CouponController value, OfferPartnerModel partner) {
    final cover = _imageUrl(partner.coverPath);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => value.openPartner(partner),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F5F5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: cover.isEmpty
                    ? Container(
                        width: 56,
                        height: 56,
                        color: _ticketRed.withOpacity(0.2),
                        child: const Icon(Icons.storefront,
                            size: 22, color: _ticketRed),
                      )
                    : EliteNetworkImage(url: cover, width: 56, height: 56),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      partner.displayName.isEmpty
                          ? 'Partner'
                          : partner.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ThemeProvider.sans(
                        size: 12,
                        weight: FontWeight.w700,
                        color: const Color(0xFF1A1A1A),
                      ),
                    ),
                    if ((partner.type ?? '').isNotEmpty)
                      Text(
                        partner.type!.toUpperCase(),
                        style: ThemeProvider.sans(
                          size: 10,
                          color: _ticketRed,
                          letterSpacing: 0.6,
                        ),
                      ),
                    if ((partner.address ?? '').isNotEmpty)
                      Text(
                        partner.address!.replaceAll('\n', ', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ThemeProvider.sans(
                          size: 11,
                          color: ThemeProvider.greyColor,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: _ticketRed),
            ],
          ),
        ),
      ),
    );
  }

  Widget _serviceCard(OfferServiceModel service) {
    final cover = _imageUrl(service.coverPath);
    final price = service.price ?? service.amount ?? 0;
    return SizedBox(
      width: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: cover.isEmpty
                ? Container(
                    height: 90,
                    width: 140,
                    color: const Color(0xFFF5F5F5),
                    child: const Icon(Icons.spa_outlined,
                        color: _ticketRed),
                  )
                : EliteNetworkImage(
                    url: cover,
                    width: 140,
                    height: 90,
                    radius: BorderRadius.circular(10),
                  ),
          ),
          const SizedBox(height: 6),
          Text(
            service.name ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ThemeProvider.sans(
              size: 12,
              weight: FontWeight.w600,
              color: const Color(0xFF1A1A1A),
            ),
          ),
          if (price > 0)
            Text(
              elitePrice('', '', price),
              style: ThemeProvider.sans(
                size: 12,
                weight: FontWeight.w700,
                color: _ticketRed,
              ),
            ),
        ],
      ),
    );
  }

  String _imageUrl(String path) {
    if (path.isEmpty) return '';
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    return '${Environments.imageURL}$path';
  }

  int? _daysLeft(String? expire) {
    if (expire == null || expire.isEmpty) return null;
    try {
      final d = DateFormat('yyyy-MM-dd').parse(expire);
      final days = d.difference(DateTime.now()).inDays;
      return days < 0 ? 0 : days;
    } catch (_) {
      return null;
    }
  }
}

class _DottedDivider extends StatelessWidget {
  const _DottedDivider();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, c) {
        final count = (c.maxWidth / 5).floor();
        return Row(
          children: List.generate(
            count,
            (_) => Expanded(
              child: Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                color: const Color(0xFFBDBDBD),
              ),
            ),
          ),
        );
      },
    );
  }
}
