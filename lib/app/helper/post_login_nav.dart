import 'package:get/get.dart';
import 'package:salon_user/app/controller/account_controller.dart';
import 'package:salon_user/app/controller/booking_controller.dart';
import 'package:salon_user/app/controller/categories_controller.dart';
import 'package:salon_user/app/controller/home_controller.dart';
import 'package:salon_user/app/controller/near_controller.dart';
import 'package:salon_user/app/controller/tabs_controller.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/helper/shared_pref.dart';

/// After guest login: choose location first, then return to the page
/// that asked for login (shop, checkout, cart, etc.).
class PostLoginNav {
  static String? route;
  static dynamic arguments;

  /// Pages to open on top of [route] after login, e.g. the cart's checkout
  /// page, so the user lands where they were heading, not one step back.
  static List<String> thenOpen = [];

  static const _skip = {
    '/',
    '/splash',
    '/welcome',
    '/login',
    '/register',
    '/reset_password',
    '/choose_location',
    '/find_location',
    '/firebase_auth',
    '/tabs',
  };

  static void capture({List<String> thenOpen = const []}) {
    final current = Get.currentRoute;
    if (_skip.contains(current)) return;
    route = current;
    arguments = Get.arguments;
    PostLoginNav.thenOpen = List<String>.from(thenOpen);
  }

  static void clear() {
    route = null;
    arguments = null;
    thenOpen = [];
  }

  /// True once the user has picked a location (it is saved on choose).
  static bool get hasSavedLocation {
    if (!Get.isRegistered<SharedPreferencesManager>()) return false;
    final prefs = Get.find<SharedPreferencesManager>();
    final lat = prefs.getDouble('lat') ?? 0;
    final lng = prefs.getDouble('lng') ?? 0;
    return lat != 0 || lng != 0;
  }

  /// After login: if login was asked for by a page (cart, checkout...) and a
  /// location is already saved, skip the location screen and go straight
  /// back. Returns false when the caller should show the location screen.
  static bool resumeIfLocationKnown() {
    if (!hasReturn || !hasSavedLocation) return false;
    finishAfterLocation();
    return true;
  }

  static bool get hasReturn {
    final r = route;
    return r != null && r.isNotEmpty && !_skip.contains(r);
  }

  static void _resetTabs() {
    Get.delete<TabsController>(force: true);
    Get.delete<HomeController>(force: true);
    Get.delete<NearController>(force: true);
    Get.delete<CategoriesController>(force: true);
    Get.delete<BookingController>(force: true);
    Get.delete<AccountController>(force: true);
  }

  static Future<void> finishAfterLocation() async {
    _resetTabs();
    final r = route;
    final a = arguments;
    final next = List<String>.from(thenOpen);
    clear();
    Get.offAllNamed(AppRouter.getTabsBarRoute());
    if (r == null || r.isEmpty || _skip.contains(r)) return;
    await Future<void>.delayed(const Duration(milliseconds: 200));
    Get.toNamed(r, arguments: a);
    for (final page in next) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      Get.toNamed(page);
    }
  }
}
