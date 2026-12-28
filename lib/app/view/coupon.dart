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
                                side:
                                    const BorderSide(color: Color(0xFF3A3A3A)),
                                foregroundColor: ThemeProvider.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (Get.isRegistered<WalletController>())
                      const SizedBox(height: 16),
                    if (value.action != 'browse') ...[
                      EliteCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ENTER COUPON CODE'.tr,
                              style: ThemeProvider.sans(
                                size: 10,
                                color: ThemeProvider.gold,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _manualCode,
                              textCapitalization: TextCapitalization.characters,
                              style: ThemeProvider.sans(size: 14),
                              decoration: InputDecoration(
                                hintText: 'Type code here',
                                hintStyle: ThemeProvider.sans(
                                  size: 13,
                                  color: ThemeProvider.greyColor,
                                ),
                                suffixIcon: TextButton(
                                  onPressed: () =>
                                      value.applyCouponByCode(_manualCode.text),
                                  child: Text(
                                    'APPLY'.tr,
                                    style: ThemeProvider.sans(
                                      size: 12,
                                      weight: FontWeight.w700,
                                      color: ThemeProvider.gold,
                                    ),
                                  ),
                                ),
                                enabledBorder: const UnderlineInputBorder(
                                  borderSide:
                                      BorderSide(color: Color(0xFF2A2A2A)),
                                ),
                                focusedBorder: const UnderlineInputBorder(
                                  borderSide:
                                      BorderSide(color: ThemeProvider.gold),
                                ),
                              ),
                            ),
                          ],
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

  Widget _couponCard(CouponController value, CouponsModel coupon) {
    final selected = value.selectedCouponCode == coupon.id.toString();
    final days = _daysLeft(coupon.expire);
    final scopeLabel = coupon.isPublicScope ? 'PUBLIC' : 'PARTNER';
    final used = coupon.alreadyUsed;
    final locked = !coupon.canApply && !used;
    // Opened from checkout: show only the coupon, not partners/services.
    final fromCheckout = value.action != 'browse';
    final hasCode = (coupon.code ?? '').trim().isNotEmpty;
    return Opacity(
      opacity: used ? 0.42 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    coupon.name ?? 'Reward',
                    style: ThemeProvider.serif(
                        size: 18, color: ThemeProvider.gold),
                  ),
                ),
                if (used || locked)
                  Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A2A2A),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: ThemeProvider.greyColor),
                    ),
                    child: Text(
                      (used ? 'ALREADY USED' : 'FIRST USER ONLY').tr,
                      style: ThemeProvider.sans(
                        size: 9,
                        weight: FontWeight.w800,
                        color: ThemeProvider.greyColor,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: ThemeProvider.gold.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: ThemeProvider.gold),
                  ),
                  child: Text(
                    coupon.discountLabel,
                    style: ThemeProvider.sans(
                      size: 10,
                      weight: FontWeight.w800,
                      color: ThemeProvider.gold,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            EliteCard(
              borderColor:
                  selected ? ThemeProvider.gold : const Color(0xFF2C2C2C),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_imageUrl(coupon.coverPath).isNotEmpty) ...[
                    SizedBox(
                      height: 140,
                      width: double.infinity,
                      child: EliteNetworkImage(
                        url: _imageUrl(coupon.coverPath),
                        height: 140,
                        radius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _chip(scopeLabel),
                      if ((coupon.upto ?? 0) > 0)
                        _chip('UP TO ${elitePrice('', '', coupon.upto)}'),
                      if (days != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: ThemeProvider.gold,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${days} ${'DAYS LEFT'.tr}',
                            style: ThemeProvider.sans(
                              size: 9,
                              weight: FontWeight.w800,
                              color: Colors.black,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if ((coupon.shortDescriptions ?? '').isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      coupon.shortDescriptions ?? '',
                      style:
                          ThemeProvider.sans(size: 13, color: Colors.white70),
                    ),
                  ],
                  if (hasCode || fromCheckout) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ThemeProvider.backgroundColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (hasCode) ...[
                                  Text(
                                    'COUPON CODE'.tr,
                                    style: ThemeProvider.sans(
                                      size: 10,
                                      color: ThemeProvider.greyColor,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    coupon.code ?? '',
                                    style: ThemeProvider.serif(
                                        size: 18, color: ThemeProvider.gold),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (hasCode)
                            OutlinedButton.icon(
                              onPressed: () {
                                Clipboard.setData(
                                    ClipboardData(text: coupon.code ?? ''));
                                successToast('Code copied');
                              },
                              icon: const Icon(Icons.copy, size: 14),
                              label: Text(
                                'Copy Code'.tr,
                                style: ThemeProvider.sans(
                                    size: 11, weight: FontWeight.w600),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: ThemeProvider.gold,
                                side:
                                    const BorderSide(color: ThemeProvider.gold),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          if (fromCheckout) ...[
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: (used || locked)
                                  ? null
                                  : () => value.applyFromCard(coupon),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: ThemeProvider.gold,
                                foregroundColor: Colors.black,
                                disabledBackgroundColor:
                                    const Color(0xFF2A2A2A),
                                visualDensity: VisualDensity.compact,
                                elevation: 0,
                              ),
                              child: Text(
                                (selected ? 'APPLIED' : 'APPLY').tr,
                                style: ThemeProvider.sans(
                                  size: 11,
                                  weight: FontWeight.w700,
                                  color: (used || locked)
                                      ? ThemeProvider.greyColor
                                      : Colors.black,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (!fromCheckout && coupon.partners.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'VALID AT'.tr,
                      style: ThemeProvider.sans(
                        size: 10,
                        color: ThemeProvider.greyColor,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _CollapsibleList(
                      key: ValueKey('partners-${coupon.id}'),
                      children: coupon.partners
                          .map((p) => _partnerCard(value, coupon, p))
                          .toList(),
                    ),
                  ],
                  if (!fromCheckout && coupon.services.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'SERVICES'.tr,
                      style: ThemeProvider.sans(
                        size: 10,
                        color: ThemeProvider.greyColor,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 158,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: coupon.services.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => _serviceCard(coupon.services[i]),
                      ),
                    ),
                  ],
                  if (!fromCheckout && coupon.canBook) ...[
                    const SizedBox(height: 14),
                    EliteGoldButton(
                      label: 'BOOK NOW'.tr,
                      onTap: () => value.bookOffer(coupon),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label) {
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: ThemeProvider.sans(
          size: 10,
          weight: FontWeight.w700,
          color: Colors.white70,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _partnerCard(
      CouponController value, CouponsModel coupon, OfferPartnerModel partner) {
    final cover = _imageUrl(partner.coverPath);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () =>
            value.openPartner(partner, serviceIds: coupon.bookableServiceIds),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A2A),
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
                        color: ThemeProvider.gold.withOpacity(0.2),
                        child: const Icon(Icons.storefront,
                            size: 22, color: ThemeProvider.gold),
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
                        size: 13,
                        weight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    if ((partner.type ?? '').isNotEmpty)
                      Text(
                        partner.type!.toUpperCase(),
                        style: ThemeProvider.sans(
                          size: 10,
                          color: ThemeProvider.gold,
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
              const Icon(Icons.chevron_right, color: ThemeProvider.gold),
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
                    color: const Color(0xFF2A2A2A),
                    child: const Icon(Icons.spa_outlined,
                        color: ThemeProvider.gold),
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
              color: Colors.white,
            ),
          ),
          if (price > 0)
            Text(
              elitePrice('', '', price),
              style: ThemeProvider.sans(
                size: 12,
                weight: FontWeight.w700,
                color: ThemeProvider.gold,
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

/// Shows the first 3 rows, then "Show more" reveals 10 more at a
/// time; "Show less" collapses back.
class _CollapsibleList extends StatefulWidget {
  final List<Widget> children;
  static const int initial = 3;
  static const int step = 10;

  const _CollapsibleList({Key? key, required this.children}) : super(key: key);

  @override
  State<_CollapsibleList> createState() => _CollapsibleListState();
}

class _CollapsibleListState extends State<_CollapsibleList> {
  int _visible = _CollapsibleList.initial;

  @override
  Widget build(BuildContext context) {
    final total = widget.children.length;
    final shown = _visible.clamp(0, total);
    final remaining = total - shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...widget.children.take(shown),
        if (total > _CollapsibleList.initial)
          TextButton.icon(
            onPressed: () => setState(() {
              _visible = remaining > 0
                  ? _visible + _CollapsibleList.step
                  : _CollapsibleList.initial;
            }),
            icon: Icon(
              remaining > 0
                  ? Icons.keyboard_arrow_down
                  : Icons.keyboard_arrow_up,
              color: ThemeProvider.gold,
            ),
            label: Text(
              remaining > 0 ? '${'Show more'.tr} ($remaining)' : 'Show less'.tr,
              style: ThemeProvider.sans(
                size: 12,
                weight: FontWeight.w700,
                color: ThemeProvider.gold,
              ),
            ),
          ),
      ],
    );
  }
}
