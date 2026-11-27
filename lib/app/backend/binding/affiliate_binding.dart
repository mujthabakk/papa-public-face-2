import 'package:get/get.dart';
import 'package:salon_user/app/controller/affiliate_controller.dart';

class AffiliateBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => AffiliateController(parser: Get.find()));
  }
}
