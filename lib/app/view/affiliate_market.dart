import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/models/affiliate_market_model.dart';
import 'package:salon_user/app/controller/affiliate_controller.dart';
import 'package:salon_user/app/helper/desktop.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/theme.dart';
import 'package:salon_user/app/view/widgets/elite_ui.dart';

class AffiliateMarketScreen extends StatelessWidget {
  const AffiliateMarketScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GetBuilder<AffiliateController>(
      builder: (value) {
        final desktop = Desktop.of(context);
        return Scaffold(
          backgroundColor: ThemeProvider.backgroundColor,
          appBar: desktop
              ? null
              : EliteAppBar(
                  showBack: true,
                  title: 'Affiliate Market'.tr,
                ),
          body: value.loading
              ? const Center(
                  child: CircularProgressIndicator(color: ThemeProvider.gold),
                )
              : RefreshIndicator(
                  color: ThemeProvider.gold,
                  onRefresh: value.load,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                        desktop ? 0 : 16, 8, desktop ? 0 : 16, 32),
                    children: [
                      if (value.loginRequired) _loginGate(),
                      if (!value.loginRequired) ...[
                        _stats(value),
                        const SizedBox(height: 18),
                        _label('LIVE PRODUCTS'.tr),
                        if (value.products.isEmpty)
                          _empty('No live affiliate products right now'.tr)
                        else
                          ...value.products.map((item) => _product(value, item)),
                        const SizedBox(height: 8),
                        _label('MY COMMISSION'.tr),
                        if (value.summary.sales.isEmpty &&
                            _extraJoined(value).isEmpty)
                          _empty('No commission yet'.tr)
                        else ...[
                          ..._extraJoined(value).map(_joined),
                          ...value.summary.sales.map(_sale),
                        ],
                      ],
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _loginGate() {
    return EliteCard(
      child: Column(
        children: [
          Text(
            'Login required to view Affiliate Market'.tr,
            textAlign: TextAlign.center,
            style: ThemeProvider.sans(size: 14),
          ),
          const SizedBox(height: 12),
          EliteGoldButton(
            label: 'Sign In'.tr,
            onTap: AppRouter.openLogin,
          ),
        ],
      ),
    );
  }

  Widget _stats(AffiliateController value) {
    return Row(
      children: [
        _stat('Credited'.tr, value.summary.creditedAmount),
        const SizedBox(width: 8),
        _stat('Commission'.tr, value.summary.totalCommission),
        const SizedBox(width: 8),
        _stat('Wallet'.tr, value.summary.walletBalance),
      ],
    );
  }

  Widget _stat(String label, double amount) {
    return Expanded(
      child: EliteCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: ThemeProvider.sans(
                    size: 11, color: ThemeProvider.greyColor)),
            const SizedBox(height: 6),
            Text(
              elitePrice('', '', amount),
              style: ThemeProvider.price(
                  size: 16, weight: FontWeight.w700, color: ThemeProvider.gold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text,
          style: ThemeProvider.sans(
              size: 11, color: ThemeProvider.gold, letterSpacing: 1.2)),
    );
  }

  Widget _empty(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(text,
          style: ThemeProvider.sans(size: 13, color: ThemeProvider.greyColor)),
    );
  }

  Widget _product(AffiliateController value, AffiliateProduct item) {
    final dates = [item.start, item.end].where((d) => d.isNotEmpty).join(' – ');
    final joining = value.joiningId == item.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: EliteCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 72,
                height: 72,
                child: item.cover.isEmpty
                    ? const ColoredBox(
                        color: ThemeProvider.surfaceAlt,
                        child: Icon(Icons.inventory_2_outlined,
                            color: ThemeProvider.gold),
                      )
                    : EliteNetworkImage(url: item.cover),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name,
                      style: ThemeProvider.sans(
                          size: 14, weight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    '${elitePrice('', '', item.sellPrice)}  ·  ${_percent(item.percent)} ${'commission'.tr}',
                    style: ThemeProvider.sans(
                        size: 12, color: ThemeProvider.greyColor),
                  ),
                  if (dates.isNotEmpty)
                    Text(dates,
                        style: ThemeProvider.sans(
                            size: 11, color: ThemeProvider.greyColor)),
                  const SizedBox(height: 8),
                  if (item.joined && item.couponCode.isNotEmpty)
                    _code(value, item)
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: item.canJoin && !joining
                            ? () => value.join(item)
                            : null,
                        child: Text(
                          joining
                              ? 'Joining...'.tr
                              : (item.joinLabel.isEmpty
                                  ? 'Join'.tr
                                  : item.joinLabel),
                          style: ThemeProvider.sans(
                            size: 13,
                            weight: FontWeight.w700,
                            color: item.canJoin
                                ? ThemeProvider.gold
                                : ThemeProvider.greyColor,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _code(AffiliateController value, AffiliateProduct item) {
    return Row(
      children: [
        Text(item.couponCode,
            style: ThemeProvider.price(
                size: 16, weight: FontWeight.w700, color: ThemeProvider.gold)),
        IconButton(
          onPressed: () => value.copyCode(item.couponCode),
          icon: const Icon(Icons.copy, size: 16, color: ThemeProvider.gold),
        ),
        IconButton(
          onPressed: () => value.shareCode(item),
          icon: const Icon(Icons.share, size: 16, color: ThemeProvider.gold),
        ),
      ],
    );
  }

  List<AffiliateProduct> _extraJoined(AffiliateController value) {
    final live = value.products.map((item) => item.id).toSet();
    return value.summary.joined
        .where((item) => item.couponCode.isNotEmpty && !live.contains(item.id))
        .toList();
  }

  Widget _joined(AffiliateProduct item) {
    if (item.couponCode.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: EliteCard(
        child: Row(
          children: [
            Expanded(
              child: Text(item.name,
                  style: ThemeProvider.sans(size: 13, weight: FontWeight.w600)),
            ),
            Text(item.couponCode,
                style: ThemeProvider.price(
                    size: 13, color: ThemeProvider.gold)),
          ],
        ),
      ),
    );
  }

  Widget _sale(AffiliateSale sale) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: EliteCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(sale.title,
                      style: ThemeProvider.sans(
                          size: 13, weight: FontWeight.w600)),
                  if (sale.code.isNotEmpty || sale.when.isNotEmpty)
                    Text(
                      [sale.code, sale.when].where((e) => e.isNotEmpty).join(' · '),
                      style: ThemeProvider.sans(
                          size: 11, color: ThemeProvider.greyColor),
                    ),
                ],
              ),
            ),
            Text(
              elitePrice('', '', sale.amount),
              style: ThemeProvider.price(
                  size: 14, weight: FontWeight.w700, color: ThemeProvider.gold),
            ),
          ],
        ),
      ),
    );
  }

  String _percent(double value) {
    if (value == value.roundToDouble()) return '${value.toInt()}%';
    return '${value.toStringAsFixed(1)}%';
  }
}
