import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/controller/service_cart_controller.dart';
import 'package:salon_user/app/util/theme.dart';

/// Gender codes used across the app and API: 0 Kids, 1 Gents, 2 Women,
/// 3 Family.
const _options = <(int, String, String)>[
  (0, 'Kids', 'assets/images/kid.png'),
  (1, 'Gents', 'assets/images/male.png'),
  (2, 'Women', 'assets/images/female.png'),
  (3, 'Family', 'assets/images/family.jpeg'),
];

/// Asks "Who is this booking for?". Only the groups every service in the
/// cart allows can be picked (a Gents-only service greys out Women, Kids
/// and Family). Returns the chosen code, also saved on
/// [ServiceCartController.bookingFor], or null if the customer closed the
/// popup or nothing can be picked, in which case booking should stop.
///
/// [confirm]: shown again at checkout with the earlier choice selected, so
/// the customer confirms it before continuing.
Future<int?> askBookingFor({bool confirm = false}) async {
  if (!Get.isRegistered<ServiceCartController>()) return null;
  final cart = Get.find<ServiceCartController>();
  final allowed = cart.allowedBookingFor;
  // Drop an earlier choice the current services no longer allow.
  final current = allowed.contains(cart.bookingFor) ? cart.bookingFor : null;
  final picked = await Get.dialog<int>(
    _BookingForDialog(selected: current, allowed: allowed, confirm: confirm),
    barrierDismissible: true,
    barrierColor: Colors.black54,
  );
  if (picked != null && allowed.contains(picked)) {
    cart.setBookingFor(picked);
    return picked;
  }
  return null;
}

class _BookingForDialog extends StatefulWidget {
  final int? selected;
  final Set<int> allowed;
  final bool confirm;

  const _BookingForDialog({
    required this.selected,
    required this.allowed,
    required this.confirm,
  });

  @override
  State<_BookingForDialog> createState() => _BookingForDialogState();
}

class _BookingForDialogState extends State<_BookingForDialog> {
  late int? _selected = widget.selected ??
      (widget.allowed.length == 1 ? widget.allowed.first : null);

  String _label(int code) =>
      _options.firstWhere((o) => o.$1 == code, orElse: () => _options[1]).$2;

  @override
  Widget build(BuildContext context) {
    final allowed = widget.allowed;
    final onlyOne = allowed.length == 1;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 330,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          decoration: BoxDecoration(
            color: ThemeProvider.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF2A2A2A)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: GestureDetector(
                  onTap: () => Get.back(),
                  child:
                      const Icon(Icons.close, color: Colors.white70, size: 20),
                ),
              ),
              Text(
                (widget.confirm
                        ? 'Confirm who this booking is for'
                        : 'Who is this booking for?')
                    .tr,
                textAlign: TextAlign.center,
                style: ThemeProvider.serif(
                  size: 20,
                  weight: FontWeight.w700,
                  color: ThemeProvider.gold,
                ),
              ),
              if (allowed.isEmpty || onlyOne) ...[
                const SizedBox(height: 8),
                Text(
                  allowed.isEmpty
                      ? 'Your selected services are for different groups. '
                              'Please book them separately.'
                          .tr
                      : '${'These services are only for'.tr} '
                          '${_label(allowed.first).tr}.',
                  textAlign: TextAlign.center,
                  style: ThemeProvider.sans(
                    size: 12,
                    color: allowed.isEmpty ? Colors.redAccent : Colors.white70,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.05,
                children: [
                  for (final o in _options)
                    _option(o.$1, o.$2, o.$3, allowed.contains(o.$1)),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _selected == null
                      ? null
                      : () => Get.back(result: _selected),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThemeProvider.gold,
                    foregroundColor: Colors.black,
                    disabledBackgroundColor: const Color(0xFF3A3A3A),
                    disabledForegroundColor: Colors.white54,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    (widget.confirm ? 'CONFIRM & CONTINUE' : 'CONTINUE').tr,
                    style: ThemeProvider.sans(
                      size: 13,
                      weight: FontWeight.w800,
                      letterSpacing: 1,
                      color: _selected == null ? Colors.white54 : Colors.black,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _option(int code, String label, String asset, bool enabled) {
    final isSelected = enabled && code == _selected;
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: InkWell(
        onTap: enabled ? () => setState(() => _selected = code) : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            color: isSelected
                ? ThemeProvider.gold.withValues(alpha: 0.12)
                : const Color(0xFF232323),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? ThemeProvider.gold : const Color(0xFF333333),
              width: isSelected ? 1.6 : 1,
            ),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipOval(
                child: Image.asset(asset,
                    width: 60, height: 60, fit: BoxFit.cover),
              ),
              const SizedBox(height: 8),
              Text(
                label.tr,
                style: ThemeProvider.sans(
                  size: 14,
                  weight: FontWeight.w700,
                  color: isSelected ? ThemeProvider.gold : Colors.white,
                ),
              ),
              if (!enabled)
                Text(
                  'Not available'.tr,
                  style: ThemeProvider.sans(
                      size: 10, color: ThemeProvider.greyColor),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Text for a booking-for code: Kids / Gents / Women / Family, or '' when
/// unknown, so callers can hide the row.
String bookingForLabel(int? code) {
  for (final o in _options) {
    if (o.$1 == code) return o.$2.tr;
  }
  return '';
}

/// "BOOKING FOR  Gents  CHANGE" row for checkout pages. Tapping CHANGE
/// reopens the popup; [onChanged] lets the page rebuild.
class BookingForTile extends StatelessWidget {
  final VoidCallback? onChanged;

  const BookingForTile({super.key, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cart = Get.isRegistered<ServiceCartController>()
        ? Get.find<ServiceCartController>()
        : null;
    final code = cart?.bookingForValid == true ? cart!.bookingFor : null;
    final label = bookingForLabel(code);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ThemeProvider.gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ThemeProvider.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.person_outline, color: ThemeProvider.gold, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('BOOKING FOR'.tr,
                    style: ThemeProvider.sans(
                        size: 10,
                        color: ThemeProvider.greyColor,
                        letterSpacing: 1.2)),
                const SizedBox(height: 2),
                Text(label.isEmpty ? 'Not selected'.tr : label,
                    style: ThemeProvider.sans(
                        size: 15,
                        weight: FontWeight.w700,
                        color: label.isEmpty
                            ? Colors.white54
                            : ThemeProvider.gold)),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              await askBookingFor();
              onChanged?.call();
            },
            child: Text((label.isEmpty ? 'SELECT' : 'CHANGE').tr,
                style: ThemeProvider.sans(
                    size: 11,
                    weight: FontWeight.w700,
                    color: ThemeProvider.gold)),
          ),
        ],
      ),
    );
  }
}
