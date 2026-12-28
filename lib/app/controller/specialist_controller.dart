import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:salon_user/app/backend/api/api_response.dart';
import 'package:salon_user/app/backend/api/handler.dart';
import 'package:salon_user/app/backend/models/categories_model.dart';
import 'package:salon_user/app/backend/models/individual_info_model.dart';
import 'package:salon_user/app/backend/models/coupons_model.dart';
import 'package:salon_user/app/backend/models/packages_model.dart';
import 'package:salon_user/app/backend/models/owner_reviews_model.dart';
import 'package:salon_user/app/backend/models/services_model.dart';
import 'package:salon_user/app/backend/models/timed_offer_model.dart';
import 'package:salon_user/app/backend/models/slot_time_model.dart';
import 'package:salon_user/app/backend/models/slots_model.dart';
import 'package:salon_user/app/backend/models/bookedslot_model.dart';
import 'package:salon_user/app/helper/slot_time.dart';
import 'package:salon_user/app/backend/models/userinfo_model.dart';
import 'package:salon_user/app/backend/parse/specialist_parse.dart';
import 'package:salon_user/app/controller/chat_controller.dart';
import 'package:salon_user/app/controller/home_controller.dart';
import 'package:salon_user/app/controller/individual_checkout_controller.dart';
import 'package:salon_user/app/controller/individual_list_controller.dart';
import 'package:salon_user/app/controller/individual_packages_controller.dart';
import 'package:salon_user/app/controller/individual_payment_controller.dart';
import 'package:salon_user/app/controller/individual_slot_controller.dart';
import 'package:salon_user/app/controller/login_controller.dart';
import 'package:salon_user/app/controller/service_cart_controller.dart';
import 'package:salon_user/app/env.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/constant.dart';
import 'package:salon_user/app/util/theme.dart';
import 'package:salon_user/app/util/toast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

class SpecialistController extends GetxController
    with GetTickerProviderStateMixin
    implements GetxService {
  final SpecialistParser parser;

  int tabID = 1;

  String title = 'Select Service'.tr;

  List<String> dayList = [
    'Sunday'.tr,
    'Monday'.tr,
    'Tuesday'.tr,
    'Wednesday'.tr,
    'Thursday'.tr,
    'Friday'.tr,
    'Saturday'.tr
  ];
  bool _isPremium = false;
  bool get isPremium => _isPremium;
  List<String> gallery = [];

  IndividualInfoModel _individualDetails = IndividualInfoModel();
  IndividualInfoModel get individualDetails => _individualDetails;

  UserInfoModel _userInfo = UserInfoModel();
  UserInfoModel get userInfo => _userInfo;

  List<CategoriesModel> _categoriesList = <CategoriesModel>[];
  List<CategoriesModel> get categoriesList => _categoriesList;

  List<PackagesModel> _packagesList = <PackagesModel>[];
  List<PackagesModel> get packagesList => _packagesList;

  String currencySide = AppConstants.defaultCurrencySide;
  String currencySymbol = AppConstants.defaultCurrencySymbol;

  List<OwnerReviewsModel> _ownerReviewsList = <OwnerReviewsModel>[];
  List<OwnerReviewsModel> get ownerReviewsList => _ownerReviewsList;

  ////////////////

  List<ServicesModel> _servicesList = <ServicesModel>[];
  List<ServicesModel> get servicesList => _servicesList;

  List<SlotTimeModel> _slotTimes = <SlotTimeModel>[];
  List<SlotTimeModel> get slotTimes => _slotTimes;
  List<String> bookedSlots = [];
  String savedDate = '';
  String selectedSlotIndex = '';
  DateTime selectedDay = DateTime.now();
  bool slotsLoading = false;
  int availabilityWeekOffset = 0;

  String selectedService = '';
  String selectedServiceName = '';

  bool apiCalled = false;
  bool reviewsCalled = false;

  int individualId = 0;
  List<int> offerServiceIds = [];
  String partnerOfferTitle = 'Flash Offers';
  final Set<Marker> markers = {};
  String getDistance = '';
  SpecialistController({required this.parser});

  late TabController tabController;

  @override
  void onInit() {
    super.onInit();
    tabController = TabController(length: 4, vsync: this);
    tabController.addListener(() {
      debugPrint(tabController.index.toString());
      if (tabController.index == 3) {
        debugPrint('get reviews');
        reviewsCalled = false;
        update();
        getOwnerReviews();
      }
    });

    int checkPremium = 0;

    List<dynamic>? arguments = Get.arguments;
    individualId = int.tryParse('${Get.arguments[0]}') ?? 0;
    if (arguments != null && arguments.length > 2) {
      offerServiceIds = parseIdList(arguments[2]);
    }

    checkPremium =
        (arguments != null && arguments.length > 1 && arguments[1] is int)
            ? arguments[1]
            : 0; // Default value to prevent errors
    if (checkPremium == 1) {
      getPremium2();
    }
    getindividualDetails();
    getPremium();

    debugPrint('individual id --> $individualId');
    currencySide = parser.getCurrencySide();
    currencySymbol = parser.getCurrencySymbol();
  }

  Future<void> getPremium() async {
    var response = await parser.getPremium({"uid": individualId});

    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);

      bool isPremium =
          myMap['is_premium'] ?? false; // Extracting `is_premium` value

      // You can store `isPremium` in a variable or state if needed
      _isPremium = isPremium; // Assuming `_isPremium` is a controller variable

      update();
    } else {
      ApiChecker.checkApi(response);
    }
  }

  void getPremium2() async {
    var response = await parser.getPremium({"uid": individualId});

    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
      // print(response.body + "QRresponse");

      bool isPremiumd =
          myMap['is_premium'] ?? false; // Extracting `is_premium` value
      // You can store `isPremium` in a variable or state if needed
      isPremiumd; // Assuming `_isPremium` is a controller variable

      if (!isPremiumd) {
        Get.dialog(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Material(
                      child: Column(
                        children: [
                          const SizedBox(height: 10),
                          const Text(
                            "Not Available...!",
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 15),
                          const Text(
                            "Feature Not Available For This Business",
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                    child: const Text('OK'),
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(0, 45),
                                      backgroundColor: ThemeProvider.pink,
                                      foregroundColor: const Color(0xFFFFFFFF),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: () {
                                      Get.back();
                                      Get.back();
                                    }),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }

      update();
    } else {
      Get.back();
      showToast('User Not Found');
      ApiChecker.checkApi(response);
    }
  }

  Future<void> getindividualDetails() async {
    var response = await parser.individualDetails({"id": individualId});
    apiCalled = true;
    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
      var body = myMap['data'];
      var salonCategories = myMap['categories'];
      var salonPackages = myMap['packages'];
      var user = myMap['userInfo'];
      var salonServices = myMap['services'];

      _individualDetails = IndividualInfoModel();
      _userInfo = UserInfoModel();
      _categoriesList = [];
      _packagesList = [];
      _servicesList = [];

      IndividualInfoModel services = IndividualInfoModel.fromJson(body);
      _individualDetails = services;
      double storeDistance = 0.0;
      double totalMeters = 0.0;
      storeDistance = Geolocator.distanceBetween(
        double.tryParse(_individualDetails.lat.toString()) ?? 0.0,
        double.tryParse(_individualDetails.lng.toString()) ?? 0.0,
        double.tryParse(parser.getLat().toString()) ?? 0.0,
        double.tryParse(parser.getLng().toString()) ?? 0.0,
      );
      totalMeters = totalMeters + storeDistance;
      double distance = double.parse((storeDistance / 1000).toStringAsFixed(2));
      debugPrint(distance.toString());
      getDistance = distance.toString();
      if (individualDetails.images != 'NA' &&
          individualDetails.images != null &&
          individualDetails.images != '') {
        var imgs = jsonDecode(individualDetails.images!);
        gallery = [];
        if (imgs.length > 0) {
          imgs.forEach((element) {
            if (element != '') {
              gallery.add(element);
            }
          });
          update();
        }
      }

      UserInfoModel userDetails = UserInfoModel.fromJson(user);
      _userInfo = userDetails;

      salonCategories.forEach((data) {
        CategoriesModel categories = CategoriesModel.fromJson(data);
        _categoriesList.add(categories);
      });
      debugPrint(categoriesList.length.toString());

      salonServices.forEach((data) {
        ServicesModel services = ServicesModel.fromJson(data);
        debugPrint(services.id.toString());
        if (Get.find<ServiceCartController>()
            .checkServiceInCart(services.id as int)) {
          services.isChecked = true;
        } else {
          services.isChecked = false;
        }
        _servicesList.add(services);
      });
      _servicesList.removeWhere((service) =>
          service.status == 0 &&
          !offerServiceIds.contains(service.id) &&
          !offerServiceIds.contains(service.serviceId));

      debugPrint('Service list' + _servicesList.length.toString());

      salonPackages.forEach((data) {
        PackagesModel packages = PackagesModel.fromJson(data);
        _packagesList.add(packages);
      });
      _packagesList.removeWhere((packages) => packages.status == 0);
      _limitToOfferServices();

      debugPrint(packagesList.length.toString());

      update();
      unawaited(_mergePartnerOffers().then((_) {
        _limitToOfferServices();
        _applyOfferServiceSelection();
        update();
      }));
      loadSlotsForDate(DateTime.now());
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  Future<void> _mergePartnerOffers() async {
    if (individualId <= 0) return;
    try {
      final response = await parser.getPartnerOffer(individualId);
      final items = ApiBody.asList(response.body, keys: const [
        'data',
        'offers',
        'items',
        'result',
        'list',
      ]);
      if (items.isEmpty) return;
      for (final item in items) {
        final row = TimedOfferRow.fromJson(item);
        if ((row.name ?? '').trim().isNotEmpty) {
          partnerOfferTitle = row.name!.trim();
        }
        for (final svc in row.services) {
          final mapped = _serviceFromPartnerOffer(row, svc);
          if ((mapped.id ?? 0) <= 0) continue;
          final idx = _servicesList.indexWhere((s) => s.id == mapped.id);
          if (idx >= 0) {
            _overlayPartnerOffer(_servicesList[idx], mapped);
          } else {
            if (Get.find<ServiceCartController>()
                .checkServiceInCart(mapped.id as int)) {
              mapped.isChecked = true;
            }
            _servicesList.insert(0, mapped);
          }
        }
      }
      _servicesList.sort((a, b) {
        if (a.isTimedOffer == b.isTimedOffer) return 0;
        return a.isTimedOffer ? -1 : 1;
      });
    } catch (e) {
      debugPrint('getPartnerOffer: $e');
    }
  }

  ServicesModel _serviceFromPartnerOffer(
      TimedOfferRow row, OfferServiceModel svc) {
    final original = svc.originalPrice ?? svc.price ?? 0;
    final sale = svc.offerPrice ?? svc.amount ?? 0;
    return ServicesModel(
      id: svc.id,
      uid: individualId,
      serviceId: svc.serviceId,
      name: svc.name,
      cover: svc.coverPath.isNotEmpty ? svc.coverPath : row.displayImage,
      price: original,
      off: sale > 0 ? sale : original,
      discount: svc.discount ?? row.discountValue,
      discountType: svc.type ?? (row.discountType == 'flat' ? 2 : 1),
      discountText: row.discountText,
      isTimedOffer: true,
      offerCode: row.displayCode,
      extraField: row.displayCode,
      status: 1,
    );
  }

  void _overlayPartnerOffer(ServicesModel existing, ServicesModel offer) {
    existing.price = offer.price;
    existing.off = offer.off;
    existing.discount = offer.discount;
    existing.discountType = offer.discountType;
    existing.discountText = offer.discountText;
    existing.isTimedOffer = true;
    existing.offerCode = offer.offerCode;
    existing.extraField = offer.extraField ?? existing.extraField;
    if ((existing.name ?? '').isEmpty) existing.name = offer.name;
    if ((existing.cover ?? '').trim().isEmpty &&
        (offer.cover ?? '').trim().isNotEmpty) {
      existing.cover = offer.cover;
    }
  }

  /// Opened from an offer: keep only that offer's services and hide the
  /// rest (other services, packages, other timed offers). Leaves the page
  /// untouched if none of the offer's ids match, so it never goes blank.
  void _limitToOfferServices() {
    if (offerServiceIds.isEmpty) return;
    final byListing = _servicesList.any((s) => offerServiceIds.contains(s.id));
    bool inOffer(ServicesModel s) => byListing
        ? offerServiceIds.contains(s.id)
        : offerServiceIds.contains(s.serviceId);
    if (!_servicesList.any(inOffer)) return;
    _servicesList.removeWhere((s) => !inOffer(s));
    _packagesList = [];
    final cateIds = _servicesList.map((s) => s.serviceId).toSet();
    _categoriesList.removeWhere((c) => !cateIds.contains(c.id));
  }

  void _applyOfferServiceSelection() {
    if (offerServiceIds.isEmpty) return;
    final cart = Get.find<ServiceCartController>();
    final hasItems = cart.savedInCart.services!.isNotEmpty ||
        cart.savedInCart.packages!.isNotEmpty;
    if (hasItems) {
      final currentId = cart.savedInCart.services!.isNotEmpty
          ? cart.getServiceFreelancerId()
          : cart.getPackageFreelancerId();
      if (currentId != individualId) {
        cart.clearCart();
      }
    }
    for (var i = 0; i < _servicesList.length; i++) {
      final service = _servicesList[i];
      final match = offerServiceIds.contains(service.id) ||
          offerServiceIds.contains(service.serviceId);
      if (match && service.isChecked != true) {
        updateServiceStatusInCart(i, true);
      }
    }
  }

  void updateServiceStatusInCart(int index, bool status) {
    debugPrint('service id $index');
    debugPrint('service status $status');
    if (index < 0 || index >= _servicesList.length) return;
    final cart = Get.find<ServiceCartController>();
    final service = _servicesList[index];
    final serviceId = service.id ?? 0;
    if (cart.cartServices.isEmpty && cart.cartPackages.isEmpty) {
      service.isChecked = status;
      if (status == true) {
        cart.addServiceToCart(service, 'individual');
      } else {
        cart.removeServiceFromCart(serviceId);
      }
    } else if (cart.cartPackages.isNotEmpty) {
      int freelancerPackagesId = cart.getPackageFreelancerId();
      if (freelancerPackagesId == service.uid) {
        service.isChecked = status;
        if (status == true) {
          cart.addServiceToCart(service, 'individual');
        } else {
          cart.removeServiceFromCart(serviceId);
        }
      } else {
        showToast(
            'We already have service or package with other Shop/Freelancer'.tr);
      }
    } else {
      int freelancerIdServices = cart.getServiceFreelancerId();

      if (freelancerIdServices == service.uid) {
        service.isChecked = status;
        if (status == true) {
          cart.addServiceToCart(service, 'individual');
        } else {
          cart.removeServiceFromCart(serviceId);
        }
      } else {
        showToast(
            'We already have service or package with other Shop/Freelancer'.tr);
        update();
      }
    }
    Get.find<HomeController>().updateScreen();
    update();
  }

  Future<void> getOwnerReviews() async {
    var response = await parser.getOwnerReviewsList({"id": individualId});
    reviewsCalled = true;
    _ownerReviewsList = [];
    update();
    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
      var body = myMap['data'];

      body.forEach((data) {
        OwnerReviewsModel reviews = OwnerReviewsModel.fromJson(data);
        _ownerReviewsList.add(reviews);
      });
      update();
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  void onServicesView(int id, String name) {
    Get.delete<IndividualListController>(force: true);
    Get.toNamed(AppRouter.getIndividualList(),
        arguments: [id, name, individualDetails.uid]);
  }

  void onPackagesDetails(int id, String name) {
    Get.delete<IndividualPackagesController>(force: true);
    Get.toNamed(AppRouter.getIndividualPackages(), arguments: [id, name]);
  }

  onMapCreated() {
    markers.add(
      Marker(
        markerId: const MarkerId('Id-1'),
        position: LatLng(
            individualDetails.lat as double, individualDetails.lng as double),
      ),
    );
  }

  Future<void> openMap() async {
    double latitude = individualDetails.lat as double;
    double longitude = individualDetails.lng as double;
    String googleUrl =
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
    var url = Uri.parse(googleUrl);
    if (!await launchUrl(
      url,
      mode: LaunchMode.externalApplication,
    )) {
      throw 'Could not launch $url';
    }
  }

  Future<void> openWebsite() async {
    final website =
        individualDetails.contactLinks.website ?? individualDetails.website;
    await openExternalUrl(website, missingMessage: 'No Website Found'.tr);
  }

  Future<void> openExternalUrl(String? raw, {String? missingMessage}) async {
    if (raw == null || raw.isEmpty || raw == 'NA') {
      showToast(missingMessage ?? 'Link not available'.tr);
      return;
    }
    var urlString = raw.trim();
    if (!urlString.startsWith('http://') && !urlString.startsWith('https://')) {
      urlString = 'https://$urlString';
    }
    try {
      final url = Uri.parse(urlString);
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        showToast('Could not open link'.tr);
      }
    } catch (_) {
      showToast('Invalid link'.tr);
    }
  }

  Future<void> openInstagram() async {
    await openExternalUrl(
      individualDetails.contactLinks.instagram,
      missingMessage: 'Instagram link not available'.tr,
    );
  }

  Future<void> openYoutube() async {
    await openExternalUrl(
      individualDetails.contactLinks.youtube,
      missingMessage: 'YouTube link not available'.tr,
    );
  }

  Future<void> openFacebook() async {
    await openExternalUrl(
      individualDetails.contactLinks.facebook,
      missingMessage: 'Facebook link not available'.tr,
    );
  }

  Future<void> openWhatsapp() async {
    final raw = individualDetails.contactLinks.whatsapp;
    if (raw == null || raw.isEmpty || raw == 'NA') {
      showToast('WhatsApp not available'.tr);
      return;
    }
    if (raw.contains('http') || raw.contains('wa.me')) {
      await openExternalUrl(raw);
      return;
    }
    final digits = raw.replaceAll(RegExp(r'[^\d+]'), '');
    final uri = Uri.parse('https://wa.me/$digits');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      showToast('WhatsApp not available'.tr);
    }
  }

  Future<void> openTwitter() async {
    await openExternalUrl(
      individualDetails.contactLinks.twitter,
      missingMessage: 'Twitter link not available'.tr,
    );
  }

  Future<void> openLinkedin() async {
    await openExternalUrl(
      individualDetails.contactLinks.linkedin,
      missingMessage: 'LinkedIn link not available'.tr,
    );
  }

  Future<void> callIndividual() async {
    if (parser.isLogin() != true) {
      Get.delete<LoginController>(force: true);
      AppRouter.openLogin();
      return;
    }
    if (!individualDetails.contactLinks.canCall) {
      showToast('Call not available'.tr);
      return;
    }
    final mobile = individualDetails.contactLinks.phone ??
        individualDetails.mobile?.toString();
    if (mobile == null || mobile.isEmpty || mobile == 'NA') {
      showToast('Phone number not available'.tr);
      return;
    }
    final uri = Uri(scheme: 'tel', path: mobile);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      showToast('Could not start call'.tr);
    }
  }

  Future<void> share() async {
    // await FlutterShare.share(
    //     title: Environments.appName,
    //     linkUrl: individualDetails.website.toString(),
    //     chooserTitle: 'Share with'.tr);

    await Share.share(
      'Checkout PapaBear App\nhttps://play.google.com/store/apps/details?id=com.papabear.userapp',
      subject: Environments.appName,
    );
  }

  void onChat() {
    if (!individualDetails.contactLinks.canChat) {
      showToast('Chat not available'.tr);
      return;
    }
    if (parser.isLogin() != true) {
      Get.delete<LoginController>(force: true);
      AppRouter.openLogin();
      return;
    }
    final name =
        '${userInfo.firstName ?? ''} ${userInfo.lastName ?? ''}'.trim();
    Get.delete<ChatController>(force: true);
    Get.toNamed(AppRouter.getChatRoutes(), arguments: [
      individualDetails.uid.toString(),
      name.isNotEmpty ? name : 'Expert',
    ]);
  }

  void onCheckout() {
    if (selectedSlotIndex.isEmpty) {
      showToast('Please select Slots'.tr);
      return;
    }
    if (parser.isLogin() != true) {
      Get.delete<LoginController>(force: true);
      AppRouter.openLogin();
      return;
    }
    Get.delete<IndividualCheckoutController>(force: true);
    Get.put(IndividualCheckoutController(parser: Get.find()));
    Get.delete<IndividualSlotController>(force: true);
    final slotCtrl = Get.put(IndividualSlotController(parser: Get.find()));
    if (savedDate.isNotEmpty) slotCtrl.savedDate = savedDate;
    slotCtrl.selectedSlotIndex = selectedSlotIndex;
    slotCtrl.selectedValue = selectedDay;
    Get.delete<IndividualPaymentController>(force: true);
    Get.toNamed(AppRouter.getIndividualPayment());
  }

  void onSelectDay(DateTime day) {
    selectedDay = DateTime(day.year, day.month, day.day);
    selectedSlotIndex = '';
    loadSlotsForDate(selectedDay);
  }

  List<DateTime> availabilityDays() {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day)
        .add(Duration(days: availabilityWeekOffset * 7));
    return List.generate(7, (i) => start.add(Duration(days: i)));
  }

  void shiftAvailabilityWeek(int delta) {
    final next = availabilityWeekOffset + delta;
    if (next < 0) return;
    availabilityWeekOffset = next;
    onSelectDay(availabilityDays().first);
  }

  void onSelectSlot(String slot) {
    if (bookedSlots.contains(slot)) return;
    selectedSlotIndex = slot;
    update();
  }

  bool isSlotBooked(String slot) => bookedSlots.contains(slot);

  Future<void> loadSlotsForDate(DateTime day) async {
    slotsLoading = true;
    selectedDay = DateTime(day.year, day.month, day.day);
    savedDate = DateFormat('yyyy-MM-dd').format(selectedDay);
    update();

    final weekId = selectedDay.weekday % 7;
    final response = await parser.getSlots({
      "week_id": weekId,
      "date": savedDate,
      "uid": individualId,
      "from": "individual",
    });
    slotsLoading = false;
    _slotTimes = [];
    bookedSlots = [];

    if (response.statusCode == 200) {
      final myMap = Map<String, dynamic>.from(response.body);
      final body = myMap['data'];
      final booked = myMap['bookedSlots'];
      if (body != null) {
        SlotModel datas = SlotModel.fromJson(body);
        if (body['slots'] != null &&
            body['slots'] != 'NA' &&
            body['slots'] != '') {
          final decoded = jsonDecode(body['slots']);
          datas.slots = List<SlotTimeModel>.from(
              decoded.map((slot) => SlotTimeModel.fromJson(slot)));
        } else {
          datas.slots = [];
        }
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        if (savedDate == today && datas.slots != null) {
          datas.slots = datas.slots!
              .where((slot) => SlotTime.isAfterNow(
                    start: slot.startTime,
                    date: savedDate,
                  ))
              .toList();
        }
        _slotTimes = datas.slots ?? [];
      }
      if (booked != null) {
        booked.forEach((element) {
          bookedSlots.add(BookedSlotModel.fromJson(element).slot.toString());
        });
      }
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }
}
