import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/helper/locale_helper.dart';
import 'package:salon_user/app/backend/models/spinner_model.dart';
import 'package:salon_user/app/controller/wallet_controller.dart';
import 'package:salon_user/app/helper/desktop.dart';
import 'package:salon_user/app/util/theme.dart';
import 'package:salon_user/app/view/widgets/elite_ui.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({Key? key}) : super(key: key);

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  @override
  Widget build(BuildContext context) {
    return GetBuilder<WalletController>(
      builder: (value) {
        final desktop = Desktop.of(context);
        return Scaffold(
          backgroundColor: ThemeProvider.backgroundColor,
          appBar: desktop
              ? null
              : EliteAppBar(
                  showBack: true,
                  title: 'Redeem Rewards'.tr,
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
                          Text('Redeem Rewards'.tr,
                              style: ThemeProvider.serif(
                                  size: 28, weight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    EliteCard(
                      child: Column(
                        children: [
                          Text('AVAILABLE BALANCE'.tr,
                            style: ThemeProvider.sans(
                              size: 11,
                              weight: FontWeight.w700,
                              color: ThemeProvider.greyColor,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            elitePrice(value.currencySide, value.currencySymbol,
                                value.amount,
                                digits: 2),
                            style: ThemeProvider.price(
                                size: 36,
                                weight: FontWeight.w700,
                                color: ThemeProvider.gold),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Wallet'.tr,
                            style: ThemeProvider.sans(
                                size: 12, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    // Shown only when the server asks (spin_credit.show_popup).
                    if (value.spinCredit?.showPopup == true &&
                        (value.spinCredit?.popupMessage ?? '').isNotEmpty)
                      _spinCreditCard(value.spinCredit!),
                    Text('HISTORY'.tr,
                      style: ThemeProvider.sans(
                        size: 11,
                        weight: FontWeight.w700,
                        color: ThemeProvider.greyColor,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (value.walletList.isEmpty)
                      const EliteApiUnavailable(
                        title: 'No wallet activity',
                        icon: Icons.account_balance_wallet_outlined,
                      )
                    else
                      ...value.walletList.map((tx) {
                        final credit = tx.isCredit;
                        final isNew = tx.hasNewFormat;
                        // New API: title (never DEPOSIT / WITHDRAW).
                        final title = isNew
                            ? (tx.title ?? tx.label ?? 'Transaction'.tr)
                            : tx.isCashback
                                ? 'Cashback'.tr
                                : tx.isAffiliate
                                    ? 'Affiliate'.tr
                                    : (tx.type ?? 'Transaction').toUpperCase();
                        final detail = isNew
                            ? tx.detailLine
                            : ((tx.note ?? '').isNotEmpty && !tx.isCashback
                                ? tx.note
                                : null);
                        final shown = tx.displayAmount ??
                            (double.tryParse(tx.amount ?? '0') ?? 0).abs();
                        final expired = tx.status == 'expired';
                        return EliteCard(
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: ThemeProvider.backgroundColor,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  expired
                                      ? Icons.timer_off_outlined
                                      : credit
                                          ? Icons.star
                                          : Icons.shopping_bag_outlined,
                                  color: expired
                                      ? Colors.redAccent
                                      : credit
                                          ? ThemeProvider.gold
                                          : ThemeProvider.greyColor,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: ThemeProvider.serif(size: 16),
                                    ),
                                    if (detail != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        detail,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: ThemeProvider.sans(
                                            size: 11,
                                            color: ThemeProvider.greyColor),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    Text(
                                      tx.createdAt ?? '',
                                      style: ThemeProvider.sans(
                                          size: 12,
                                          color: ThemeProvider.greyColor),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${credit ? '+' : '-'}${elitePrice(
                                      value.currencySide,
                                      value.currencySymbol,
                                      shown,
                                      digits: 2,
                                    )}',
                                    style: ThemeProvider.sans(
                                      size: 13,
                                      weight: FontWeight.w700,
                                      color: credit
                                          ? ThemeProvider.gold
                                          : ThemeProvider.greyColor,
                                    ).copyWith(
                                      decoration: expired
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  if (tx.statusLabel != null) ...[
                                    const SizedBox(height: 6),
                                    _statusBadge(tx.statusLabel!, tx.status),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
        );
      },
    );
  }

  /// status: active, received, used, expired.
  Widget _statusBadge(String text, String? status) {
    final Color c = switch (status) {
      'active' => ThemeProvider.gold,
      'received' => const Color(0xFF4CAF50),
      'used' => const Color(0xFF64B5F6),
      'expired' => Colors.redAccent,
      _ => ThemeProvider.greyColor,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.6)),
      ),
      child: Text(
        text,
        style: ThemeProvider.sans(size: 10, weight: FontWeight.w700, color: c),
      ),
    );
  }

  /// Spin & Win credit: usable only this month, resets on the 1st.
  Widget _spinCreditCard(SpinCredit c) {
    final until = c.expiresAt == null
        ? ''
        : ' ${'until'.tr} ${c.expiresAt!.day}/${c.expiresAt!.month}/${c.expiresAt!.year}';
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ThemeProvider.gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ThemeProvider.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.casino_outlined, color: ThemeProvider.gold, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${'Spin & Win credit'.tr}: ${AppCurrency.format(c.usableAmount)}',
                  style: ThemeProvider.sans(
                    size: 14,
                    weight: FontWeight.w700,
                    color: ThemeProvider.gold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  c.popupMessage ??
                      c.expiryMessage ??
                      '${'Use it this month'.tr}$until. ${'On the 1st it resets to'.tr} ${AppCurrency.format(0)}.',
                  style: ThemeProvider.sans(size: 12, color: Colors.white70)
                      .copyWith(height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}
