import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/view/widgets/booking_for_dialog.dart';
import 'package:salon_user/app/controller/appointment_detail_controller.dart';
import 'package:salon_user/app/env.dart';
import 'package:salon_user/app/helper/desktop.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/helper/tax_availability.dart';
import 'package:salon_user/app/util/theme.dart';
import 'package:salon_user/app/view/widgets/elite_ui.dart';

class AppointmentDetailScreen extends StatefulWidget {
  const AppointmentDetailScreen({Key? key}) : super(key: key);

  @override
  State<AppointmentDetailScreen> createState() =>
      _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends State<AppointmentDetailScreen> {
  @override
  Widget build(BuildContext context) {
    return GetBuilder<AppointmentDetailController>(
      builder: (value) {
        final desktop = Desktop.of(context);
        return Scaffold(
          backgroundColor: ThemeProvider.backgroundColor,
          appBar: desktop
              ? null
              : EliteAppBar(
                  showBack: true,
                  title: 'Invoice'.tr,
                  onMore: value.openHelpModal,
                ),
          body: value.apiCalled != true
              ? const Center(
                  child: CircularProgressIndicator(color: ThemeProvider.gold),
                )
              : desktop
                  ? WebInnerPage(
                      title: 'Invoice'.tr,
                      main: Column(
                        children: [
                          _successHeader(value),
                          const SizedBox(height: 22),
                          _transactionCard(value),
                          const SizedBox(height: 14),
                          _receiptCard(value),
                          const SizedBox(height: 14),
                          _providerCard(value),
                        ],
                      ),
                      side: _bottomBar(value),
                    )
                  : ListView(
                      padding: Desktop.pagePadding(context),
                      children: [
                        _successHeader(value),
                        const SizedBox(height: 22),
                        _transactionCard(value),
                        const SizedBox(height: 14),
                        _receiptCard(value),
                        const SizedBox(height: 14),
                        _providerCard(value),
                      ],
                    ),
          bottomNavigationBar: desktop || value.apiCalled == false
              ? const SizedBox()
              : _bottomBar(value),
        );
      },
    );
  }

  Widget _successHeader(AppointmentDetailController value) {
    final cancelled =
        value.appointmentInfo.status == 5 || value.appointmentInfo.status == 6;
    final paid = value.isPaid;
    final title = cancelled
        ? value.orderStatus.toUpperCase()
        : paid
            ? 'PAYMENT SUCCESSFUL'
            : value.showPayNow
                ? 'PAYMENT PENDING'
                : value.orderStatus.toUpperCase();
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: ThemeProvider.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: ThemeProvider.gold.withValues(alpha: 0.28),
                blurRadius: 22,
              ),
            ],
          ),
          child: Center(
            child: Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: ThemeProvider.gold,
                shape: BoxShape.circle,
              ),
              child: Icon(
                cancelled
                    ? Icons.close
                    : paid
                        ? Icons.check
                        : Icons.payments_outlined,
                color: Colors.black,
                size: 24,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          style: ThemeProvider.sans(
            size: 11,
            weight: FontWeight.w700,
            color: ThemeProvider.gold,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _money(value.grandTotal, value),
          style: ThemeProvider.price(
              size: 32, weight: FontWeight.w700, color: ThemeProvider.gold),
        ),
        if (value.paymentOptions?.message.isNotEmpty == true &&
            !value.isPaid) ...[
          const SizedBox(height: 10),
          Text(
            value.paymentOptions!.message,
            textAlign: TextAlign.center,
            style: ThemeProvider.sans(
              size: 12,
              color: ThemeProvider.greyColor,
            ),
          ),
        ],
      ],
    );
  }

  Widget _transactionCard(AppointmentDetailController value) {
    final methodIndex = value.appointmentInfo.payMethod ?? 0;
    final method = methodIndex >= 0 && methodIndex < value.paymentName.length
        ? value.paymentName[methodIndex]
        : 'NA';
    return EliteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TRANSACTION DETAILS'.tr,
            style: ThemeProvider.sans(
              size: 11,
              weight: FontWeight.w700,
              color: ThemeProvider.greyColor,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          _kv('Date', value.savedDate),
          _kv('Time', value.slot),
          if (bookingForLabel(value.appointmentInfo.bookingFor).isNotEmpty)
            _kv('Booking For',
                bookingForLabel(value.appointmentInfo.bookingFor)),
          _kv('Transaction ID', '#PB-${value.appointmentId}',
              valueColor: ThemeProvider.gold, valueWeight: FontWeight.w700),
          _kv('Payment Method', method),
          _kv('Status', value.orderStatus),
        ],
      ),
    );
  }

  Widget _receiptCard(AppointmentDetailController value) {
    final services = value.appointmentInfo.items?.services ?? [];
    final packages = value.appointmentInfo.items?.packages ?? [];
    return EliteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ITEMIZED RECEIPT'.tr,
            style: ThemeProvider.sans(
              size: 11,
              weight: FontWeight.w700,
              color: ThemeProvider.greyColor,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          ...services.map(
            (s) => _itemRow(
              s.name.toString(),
              _genderLabel(s.gender),
              _money(s.amountWithoutTax, value),
            ),
          ),
          ...packages.map(
            (p) => _itemRow(
              p.name.toString(),
              'Package',
              _money(p.off ?? p.price, value),
            ),
          ),
          if (_positive(value.discount))
            _itemRow(
              'Discount'.tr,
              'Applied offer'.tr,
              _money(value.discount, value),
              muted: true,
            ),
          if (_positive(value.walletDiscount))
            _itemRow(
              'Wallet'.tr,
              '',
              _money(value.walletDiscount, value),
              muted: true,
            ),
          if (_positive(value.distanceCost))
            _itemRow(
              'Distance Cost'.tr,
              'Travel'.tr,
              _money(value.distanceCost, value),
              muted: true,
            ),
          if (TaxAvailability.showTax && _positive(value.serviceTax))
            _itemRow(
              'Taxes'.tr,
              TaxAvailability.taxTypeLabel == 'Tax'
                  ? 'Service tax'.tr
                  : TaxAvailability.taxTypeLabel,
              _money(value.serviceTax, value),
              muted: true,
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: List.generate(
                24,
                (i) => Expanded(
                  child: Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    color: const Color(0xFF3A3A3A),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              Text('Total Paid'.tr,
                  style: ThemeProvider.sans(size: 16, weight: FontWeight.w600)),
              const Spacer(),
              Text(
                _money(value.grandTotal, value),
                style: ThemeProvider.price(
                    size: 18,
                    weight: FontWeight.w700,
                    color: ThemeProvider.gold),
              ),
            ],
          ),
          if (value.showCashback)
            EliteCashbackHint(
              percentage: value.cashbackPercent,
              previewAmount: value.cashbackPreview,
              currencySide: value.currencySide,
              currencySymbol: value.currencySymbol,
              credited: value.cashbackCredited,
              onTap: value.cashbackCredited ? value.openWallet : null,
            ),
        ],
      ),
    );
  }

  Widget _providerCard(AppointmentDetailController value) {
    final info = value.appointmentInfo;
    final salon = info.salonInfo;
    final owner = info.ownerInfo;
    final individual = info.individualInfo;
    final isSalon = (info.salonId ?? 0) != 0 && salon != null;
    final name = isSalon
        ? (salon.name ?? '').toString()
        : '${owner?.firstName ?? ''} ${owner?.lastName ?? ''}'.trim();
    final address = isSalon
        ? (salon.address ?? '').toString()
        : (individual?.address ?? '').toString();
    final image = isSalon
        ? '${Environments.imageURL}${salon.cover ?? ''}'
        : '${Environments.imageURL}${owner?.cover ?? ''}';
    final id = isSalon
        ? (info.salonId ?? 0).toString()
        : (info.freelancerId ?? 0).toString();
    final displayName = name.isEmpty ? 'Provider'.tr : name;
    return EliteCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 56,
              height: 56,
              child: EliteNetworkImage(url: image),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(displayName, style: ThemeProvider.serif(size: 16)),
                const SizedBox(height: 4),
                Text(
                  address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ThemeProvider.sans(
                      size: 12, color: ThemeProvider.greyColor),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: owner == null
                ? null
                : () => value.onContactInfo(
                      displayName,
                      owner.mobile ?? '',
                      owner.email ?? '',
                      id,
                    ),
            icon: const Icon(Icons.chat_bubble_outline,
                color: ThemeProvider.gold),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(AppointmentDetailController value) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value.showPayNow) ...[
              EliteGoldButton(
                label: value.payingNow ? 'PLEASE WAIT...' : 'PAY NOW',
                icon: Icons.payment,
                enabled: !value.payingNow,
                onTap: value.onPayNow,
              ),
              const SizedBox(height: 10),
            ],
            if (value.showCodHint) ...[
              Text(
                'Or pay by cash (COD) at the shop'.tr,
                textAlign: TextAlign.center,
                style: ThemeProvider.sans(
                  size: 12,
                  color: ThemeProvider.greyColor,
                ),
              ),
              const SizedBox(height: 10),
            ],
            EliteGoldButton(
              label: 'DOWNLOAD RECEIPT'.tr,
              icon: Icons.download,
              onTap: value.launchInBrowser,
            ),
            const SizedBox(height: 10),
            EliteGoldButton(
              label: 'BOOK AGAIN'.tr,
              icon: Icons.replay,
              onTap: value.bookAgain,
            ),
            const SizedBox(height: 10),
            EliteGoldButton(
              label: 'BACK TO HOME'.tr,
              outlined: true,
              icon: Icons.home_outlined,
              onTap: () {
                Get.offAllNamed(AppRouter.getTabsBarRoute());
              },
            ),
            if (value.canManageBooking) ...[
              const SizedBox(height: 10),
              EliteGoldButton(
                label: 'Reschedule'.tr,
                icon: Icons.schedule,
                onTap: value.goReschedule,
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => value.onUpdateAppointmentStatus(5),
                child: Text(
                  'Cancel Appointment'.tr,
                  style: ThemeProvider.sans(
                    size: 12,
                    weight: FontWeight.w700,
                    color: ThemeProvider.logoutRose,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
            if (value.appointmentInfo.status == 4) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => value
                    .onAddReview(value.appointmentInfo.freelancerId as int),
                child: Text(
                  'ADD REVIEW'.tr,
                  style: ThemeProvider.sans(
                    size: 12,
                    weight: FontWeight.w700,
                    color: ThemeProvider.gold,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _kv(String label, String value,
      {Color? valueColor, FontWeight? valueWeight}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Text(label,
              style:
                  ThemeProvider.sans(size: 13, color: ThemeProvider.greyColor)),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: ThemeProvider.sans(
                size: 13,
                weight: valueWeight ?? FontWeight.w500,
                color: valueColor ?? ThemeProvider.whiteColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(String title, String subtitle, String price,
      {bool muted = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: muted
                      ? ThemeProvider.sans(
                          size: 13, color: ThemeProvider.greyColor)
                      : ThemeProvider.sans(size: 14, weight: FontWeight.w600),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: ThemeProvider.sans(
                        size: 11, color: ThemeProvider.greyColor),
                  ),
                ],
              ],
            ),
          ),
          Text(
            price,
            style: ThemeProvider.price(
              size: 13,
              weight: FontWeight.w600,
              color: muted ? ThemeProvider.greyColor : ThemeProvider.gold,
            ),
          ),
        ],
      ),
    );
  }

  String _genderLabel(int? gender) {
    switch (gender) {
      case 0:
        return 'Kids';
      case 1:
        return 'Male';
      case 2:
        return 'Female';
      default:
        return 'Service';
    }
  }

  bool _positive(dynamic amount) {
    return (double.tryParse(amount.toString()) ?? 0) > 0;
  }

  String _money(dynamic amount, AppointmentDetailController value) {
    return elitePrice(
      value.currencySide,
      value.currencySymbol,
      double.tryParse(amount.toString()) ?? 0,
      digits: 2,
    );
  }
}
