import 'dart:convert';

import 'package:date_picker_timeline/date_picker_timeline.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:jiffy/jiffy.dart';
import 'package:salon_user/app/backend/api/handler.dart';
import 'package:salon_user/app/backend/models/bookedslot_model.dart';
import 'package:salon_user/app/backend/models/slot_time_model.dart';
import 'package:salon_user/app/backend/models/slots_model.dart';
import 'package:salon_user/app/backend/models/specialist_model.dart';
import 'package:salon_user/app/backend/parse/slot_parse.dart';
import 'package:salon_user/app/controller/checkout_controller.dart';
import 'package:salon_user/app/controller/payment_controller.dart';
import 'package:salon_user/app/controller/service_cart_controller.dart';
import 'package:salon_user/app/controller/services_controller.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/helper/slot_time.dart';
import 'package:salon_user/app/util/theme.dart';
import 'package:salon_user/app/util/toast.dart';

class SlotController extends GetxController implements GetxService {
  final SlotParser parser;

  bool selected = false;
  String savedDate = '';
  List<String> bookedSlots = [];
  bool haveData = false;
  String selectedSlotIndex = '';
  DatePickerController controller = DatePickerController();
  DateTime selectedValue = DateTime.now();
  List<String> dayList = [
    'Sunday'.tr,
    'Monday'.tr,
    'Tuesday'.tr,
    'Wednesday'.tr,
    'Thursday'.tr,
    'Friday'.tr,
    'Saturday'.tr
  ];

  bool isChecked = false;

  List<SpecialistModel> _specialistList = <SpecialistModel>[];
  List<SpecialistModel> get specialistList => _specialistList;

  bool apiCalled = false;
  String uid = '';

  SlotModel _slotList = SlotModel();
  SlotModel get slotList => _slotList;

  String selectedSpecialist = '';

  /// Day of the week (index in [dayList]) of [savedDate], so the times can be
  /// loaded again for the same day when the stylist changes.
  int savedWeekId = 0;

  /// Only the newest times request may update the page (the user can tap
  /// stylists or dates faster than the server answers).
  int _slotRequestId = 0;

  SlotController({required this.parser});

  @override
  void onInit() {
    super.onInit();

    final cart = Get.isRegistered<ServiceCartController>()
        ? Get.find<ServiceCartController>().savedInCart
        : Get.find<CheckoutController>().savedInCart;

    if ((cart.services ?? []).isNotEmpty || (cart.packages ?? []).isNotEmpty) {
      if ((cart.services ?? []).isNotEmpty) {
        uid = cart.services![0].uid.toString();
      } else if ((cart.packages ?? []).isNotEmpty) {
        uid = cart.packages![0].uid.toString();
      }

      var dayName = Jiffy.now().format(pattern: "EEEE"); // Tuesday
      debugPrint(dayName);
      int index = dayList.indexOf(dayName);
      var date = Jiffy.now().format(pattern: 'yyyy-MM-dd');
      savedDate = date;
      savedWeekId = index;
      update();
      _loadBookingData(index, date);
    } else {
      onBack();
    }
  }

  Future<void> _loadBookingData(int index, String date) async {
    await Future.wait([
      getSlotsForBookings(index, date),
      getSpecialist(),
    ]);
    apiCalled = true;
    update();
  }

  Future<void> getSpecialist() async {
    _specialistList = [];
    if (uid.isEmpty) {
      _useSalonSpecialistsFallback();
      update();
      return;
    }

    try {
      var response = await parser.getSpecialist({"id": uid});
      if (response.statusCode == 200) {
        Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
        var salonSpecialist = myMap['data'] ?? myMap['specialist'];
        if (salonSpecialist is List) {
          for (final data in salonSpecialist) {
            try {
              final specialist =
                  SpecialistModel.fromJson(Map<String, dynamic>.from(data));
              if (specialist.status != 0) {
                _specialistList.add(specialist);
              }
            } catch (e) {
              debugPrint('Skip specialist parse: $e');
            }
          }
        }
      } else {
        ApiChecker.checkApi(response);
      }
    } catch (e) {
      debugPrint('getSpecialist error: $e');
    }

    if (_specialistList.isEmpty) {
      _useSalonSpecialistsFallback();
    }
    debugPrint('Active specialists: ${_specialistList.length}');
    update();
  }

  void _useSalonSpecialistsFallback() {
    if (!Get.isRegistered<ServicesController>()) return;
    final fromSalon = Get.find<ServicesController>().specialistList;
    if (fromSalon.isEmpty) return;
    _specialistList = fromSalon.where((s) => s.status != 0).toList();
  }

// Updated method with proper time sorting
  Future<void> getSlotsForBookings(int index, String date) async {
    final requestId = ++_slotRequestId;
    final partnerUid = int.tryParse(uid) ??
        (Get.isRegistered<ServiceCartController>()
            ? Get.find<ServiceCartController>().salonId
            : 0);
    final specialistId = int.tryParse(selectedSpecialist) ?? 0;
    var response = await parser.getSlots(
      {
        "week_id": index,
        "date": date,
        "uid": partnerUid,
        "from": "salon",
        // Times of the chosen stylist (booked in the app, at the shop, on
        // leave or not working come back in bookedSlots). 0 = nobody chosen.
        if (specialistId > 0) "specialist_id": specialistId,
      },
    );
    if (requestId != _slotRequestId) return; // a newer request is running

    if (response.statusCode == 200) {
      Map<String, dynamic> myMap = Map<String, dynamic>.from(response.body);
      var body = myMap['data'];
      var booked = myMap['bookedSlots'];
      _slotList = SlotModel();

      if (body != null) {
        haveData = true;
        SlotModel datas = SlotModel.fromJson(body);

        // Decode `slots` correctly since it's a stringified JSON array
        if (body['slots'] != null &&
            body['slots'] != 'NA' &&
            body['slots'] != '') {
          List<dynamic> slotList = jsonDecode(body['slots']);
          datas.slots =
              slotList.map((slot) => SlotTimeModel.fromJson(slot)).toList();
        } else {
          datas.slots = []; // Ensure it's not null
        }

        // Get current date and time
        DateTime now = DateTime.now();
        String todayDate = DateFormat('yyyy-MM-dd').format(now);

        if (date == todayDate) {
          datas.slots = datas.slots!.where((slot) {
            return SlotTime.isAfterNow(start: slot.startTime, date: date);
          }).toList();
        }

        // Sort slots by start time in ascending order
        if (datas.slots != null && datas.slots!.isNotEmpty) {
          datas.slots!.sort((a, b) {
            try {
              // Parse time strings to DateTime for proper comparison
              DateTime timeA = DateFormat('hh:mm a').parse(a.startTime!);
              DateTime timeB = DateFormat('hh:mm a').parse(b.startTime!);
              return timeA.compareTo(timeB);
            } catch (e) {
              print("Error sorting slots: $e");
              // If parsing fails, try string comparison as fallback
              return a.startTime!.compareTo(b.startTime!);
            }
          });

          print("Slots after sorting:");
          for (var slot in datas.slots!) {
            print(
                "${slot.startTime} - ${slot.endTime} (Available: ${slot.available})");
          }
        }

        _slotList = datas;
        update();
      }

      bookedSlots = [];
      if (booked is List) {
        for (final element in booked) {
          BookedSlotModel slot = BookedSlotModel.fromJson(element);
          bookedSlots.add(slot.slot.toString());
        }
      }
      _clearSelectedSlotIfTaken();
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  /// The chosen time is no longer free (other stylist, or someone else took
  /// it): drop it and ask for a new one.
  void _clearSelectedSlotIfTaken() {
    if (selectedSlotIndex.isEmpty) return;
    if (!bookedSlots.contains(selectedSlotIndex)) return;
    selectedSlotIndex = '';
    showToast('This time is not free anymore. Please choose another time.'.tr);
  }

  /// Load the times of the current day again (after a failed booking).
  Future<void> reloadSlots({bool clearSelection = false}) async {
    if (clearSelection) selectedSlotIndex = '';
    update();
    await getSlotsForBookings(savedWeekId, savedDate);
  }

// Helper method if you want to sort slots separately
  List<SlotTimeModel> sortSlotsByTime(List<SlotTimeModel> slots) {
    if (slots.isEmpty) return slots;

    List<SlotTimeModel> sortedSlots = List.from(slots);

    sortedSlots.sort((a, b) {
      try {
        // Convert 12-hour format to 24-hour for proper comparison
        DateTime timeA = DateFormat('hh:mm a').parse(a.startTime!);
        DateTime timeB = DateFormat('hh:mm a').parse(b.startTime!);

        return timeA.compareTo(timeB);
      } catch (e) {
        print("Error parsing time for sorting: $e");
        // Fallback to string comparison if parsing fails
        return a.startTime!.compareTo(b.startTime!);
      }
    });

    return sortedSlots;
  }

// Alternative helper method using 24-hour conversion
  DateTime convertTo24HourFormat(String time12Hour) {
    try {
      return DateFormat('hh:mm a').parse(time12Hour);
    } catch (e) {
      print("Error converting time format: $e");
      // Return a default time if parsing fails
      return DateTime(2000, 1, 1, 0, 0);
    }
  }

  Color getColor(Set<MaterialState> states) {
    return ThemeProvider.appColor;
  }

  bool isBooked(String slot) {
    return bookedSlots.contains(slot) ? true : false;
  }

  void onSelectSlot(String slot) {
    if (!bookedSlots.contains(slot)) {
      selectedSlotIndex = slot;
      update();
    }
  }

  void onBack() {
    var context = Get.context as BuildContext;
    Navigator.of(context).pop(true);
  }

  void onDateChange(DateTime date) {
    selectedSlotIndex = '';
    haveData = false;
    debugPrint(date.toString());
    var dayName = Jiffy.parseFromDateTime(date).format(pattern: "EEEE");
    var selectedDate =
        Jiffy.parseFromDateTime(date).format(pattern: 'yyyy-MM-dd');
    savedDate = selectedDate;
    update();
    debugPrint(dayName);
    int index = dayList.indexOf(dayName);
    debugPrint(index.toString());
    savedWeekId = index;
    getSlotsForBookings(index, selectedDate);
  }

  void onPayment() {
    if (selectedSlotIndex == '') {
      showToast('Please select Slots'.tr);
      return;
    }
    if (selectedSpecialist == '' && specialistList.isNotEmpty) {
      showToast('Please select specialist'.tr);
      return;
    }
    Get.delete<PaymentController>(force: true);
    Get.toNamed(AppRouter.getPaymentRoutes());
  }

  void addToCart() {
    if (!Get.isRegistered<ServiceCartController>()) {
      showToast('Please select services'.tr);
      return;
    }
    final cart = Get.find<ServiceCartController>();
    cart.calcuate();
    final services = cart.savedInCart.services ?? [];
    final packages = cart.savedInCart.packages ?? [];
    if (services.isEmpty && packages.isEmpty) {
      showToast('Please select services'.tr);
      return;
    }
    successToast('Added to cart'.tr);
    Get.delete<CheckoutController>(force: true);
    Get.offNamed(AppRouter.getCheckoutRoutes());
  }

  void saveSpecialist(int id) {
    debugPrint(id.toString());
    if (selectedSpecialist == id.toString()) return;
    selectedSpecialist = id.toString();
    update();
    // Free times depend on the stylist: load this day again for them.
    getSlotsForBookings(savedWeekId, savedDate);
  }

  // void onCheckout() {
  //   if (parser.isLogin() == true) {
  //     if (selectedSlotIndex == '' || selectedSlotIndex.isEmpty) {
  //       showToast('Please select Slot');
  //       return;
  //     }
  //     Get.delete<CheckoutController>(force: true);
  //     Get.toNamed(AppRouter.getCheckoutRoute());
  //   } else {
  //     debugPrint('go to login');
  //     Get.delete<CheckoutController>(force: true);
  //     Get.toNamed(AppRouter.getLoginRoute(), arguments: ['booking']);
  //   }
  // }
}
