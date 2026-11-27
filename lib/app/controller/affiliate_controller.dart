import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/models/affiliate_market_model.dart';
import 'package:salon_user/app/backend/parse/affiliate_parse.dart';
import 'package:salon_user/app/util/toast.dart';
import 'package:share_plus/share_plus.dart';

class AffiliateController extends GetxController implements GetxService {
  final AffiliateParser parser;

  AffiliateController({required this.parser});

  bool loading = true;
  bool loginRequired = false;
  String message = '';
  int? joiningId;
  List<AffiliateProduct> products = [];
  AffiliateSummary summary = const AffiliateSummary(
    creditedAmount: 0,
    totalCommission: 0,
    walletBalance: 0,
    joined: [],
    sales: [],
  );

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      update();
    }
    if (!parser.isLoggedIn()) {
      loginRequired = true;
      loading = false;
      products = [];
      update();
      return;
    }
    try {
      final market = await parser.market();
      final mine = await parser.mine();
      loginRequired = market.loginRequired;
      message = market.message;
      products = market.products;
      summary = mine;
    } catch (_) {
      message = 'Could not load Affiliate Market';
    }
    loading = false;
    update();
  }

  Future<void> join(AffiliateProduct product) async {
    if (joiningId != null || product.joined || !product.canJoin) return;
    joiningId = product.id;
    update();
    final result = await parser.join(product.id);
    joiningId = null;
    if (!result.ok) {
      showToast(result.message.isEmpty
          ? 'Unable to join this product'.tr
          : result.message);
      update();
      return;
    }
    products = products.map((item) {
      if (item.id != product.id) return item;
      return item.copyWith(
        joined: true,
        couponCode: result.code,
        percent: result.percent > 0 ? result.percent : item.percent,
      );
    }).toList();
    successToast(result.alreadyJoined
        ? 'You already joined. Code ${result.code}'.tr
        : 'Your code is ${result.code}'.tr);
    update();
    load(silent: true);
  }

  void copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    successToast('Copied to clipboard'.tr);
  }

  Future<void> shareCode(AffiliateProduct product) async {
    final code = product.couponCode;
    if (code.isEmpty) return;
    await Share.share(
      '${'Use my Papa Bear code'.tr} $code ${'on'.tr} ${product.name}.',
    );
  }
}
