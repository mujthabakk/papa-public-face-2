import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:salon_user/app/backend/api/api_response.dart';
import 'package:salon_user/app/backend/api/handler.dart';
import 'package:salon_user/app/backend/models/banner_model.dart';
import 'package:salon_user/app/backend/models/categories_model.dart';
import 'package:salon_user/app/backend/models/facilities_model.dart';
import 'package:salon_user/app/backend/models/products_list_model.dart';
import 'package:salon_user/app/backend/models/salon_model.dart';
import 'package:salon_user/app/backend/models/search_individual_model.dart';
import 'package:salon_user/app/backend/parse/search_parse.dart';
import 'package:salon_user/app/controller/categories_controller.dart';
import 'package:salon_user/app/controller/categories_list_controller.dart';
import 'package:salon_user/app/controller/home_controller.dart';
import 'package:salon_user/app/controller/filter_controller.dart';
import 'package:salon_user/app/controller/products_details_controller.dart';
import 'package:salon_user/app/controller/services_controller.dart';
import 'package:salon_user/app/controller/specialist_controller.dart';
import 'package:salon_user/app/controller/tabs_controller.dart';
import 'package:salon_user/app/controller/top_products_controller.dart';
import 'package:salon_user/app/helper/router.dart';
import 'package:salon_user/app/util/constant.dart';
import 'package:url_launcher/url_launcher.dart';

enum Gender { kid, male, female, family }

enum SearchMode { general, category }

class UnifiedSearchController extends GetxController implements GetxService {
  final SearchParser parser;
  TextEditingController searchController = TextEditingController();
  RxBool isEmpty = true.obs;
  String lastSearch = '';

  List<SalonModel> _salonList = <SalonModel>[];
  List<SalonModel> get salonList => _salonList;

  List<SearchIndividualModel> _individualList = <SearchIndividualModel>[];
  List<SearchIndividualModel> get individualList => _individualList;

  List<SalonModel> _serviceList = <SalonModel>[];
  List<SalonModel> _localShops = <SalonModel>[];
  List<SearchIndividualModel> _localFreelancers = <SearchIndividualModel>[];
  List<SalonModel> _localServices = <SalonModel>[];
  List<ProductsListModel> _productList = <ProductsListModel>[];
  List<ProductsListModel> _localProducts = <ProductsListModel>[];
  Timer? _searchDebounce;

  bool _isRealServiceName(String? name) {
    final n = (name ?? '').trim().toLowerCase();
    return n.isNotEmpty && n != 'unknown service';
  }

  bool _hit(String q, List<String?> fields) {
    if (q.isEmpty) return true;
    final blob = fields
        .where((f) => f != null && f.trim().isNotEmpty)
        .map((f) => f!.toLowerCase())
        .join(' ');
    if (blob.isEmpty) return false;
    final needle = q.toLowerCase().trim();
    if (blob.contains(needle)) return true;
    final tokens =
        needle.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return false;
    if (tokens.every((t) => blob.contains(t))) return true;
    return tokens.any((t) => t.length > 2 && blob.contains(t));
  }

  bool get _genderFilterActive => isMale || isFemale || isKid || isFamily;

  bool get _extraFilters =>
      rateSelected || _genderFilterActive || facilitiesIds.isNotEmpty;

  /// Matches if the partner serves the selected group: any value in
  /// `genders`, falling back to the single `gender`.
  bool _matchesSelectedGender(int? gender, [List<int> genders = const []]) {
    if (!_genderFilterActive) return true;
    if (genders.isNotEmpty) return genders.contains(genderId);
    return gender == genderId;
  }

  List<SalonModel> _filterShops(List<SalonModel> source) {
    final q = searchValue.trim().toLowerCase();
    if (q.isEmpty && !hasSearched && !browsingCatalog) return <SalonModel>[];
    return source.where((s) {
      if (!_matchesSelectedGender(s.gender, s.genders)) return false;
      if (q.isEmpty && !_extraFilters) return true;
      if (rateSelected && (s.rating ?? 0) + 0.05 < starValue.value) {
        return false;
      }
      final distance = s.distance ?? 0;
      if (distance > 0 &&
          (distance < currentRangeValues.value.start ||
              distance > currentRangeValues.value.end)) {
        return false;
      }
      final price = (s.off ?? 0) > 0 ? s.off! : (s.price ?? 0);
      if (price > 0 &&
          (price < currentRangeValuesPrice.value.start ||
              price > currentRangeValuesPrice.value.end)) {
        return false;
      }
      if (q.isEmpty) return true;
      return _hit(q, [s.name, s.address]);
    }).toList();
  }

  List<SalonModel> _filterServices(List<SalonModel> source) {
    final q = searchValue.trim().toLowerCase();
    if (q.isEmpty && !hasSearched && !browsingCatalog) return <SalonModel>[];
    return source.where((s) {
      if (!_matchesSelectedGender(s.gender, s.genders)) return false;
      if (q.isEmpty) return true;
      return _hit(q, [s.serviceName, s.name, s.address]);
    }).toList();
  }

  List<ProductsListModel> _filterProducts(List<ProductsListModel> source) {
    final q = searchValue.trim().toLowerCase();
    if (q.isEmpty && !hasSearched && !browsingCatalog) {
      return <ProductsListModel>[];
    }
    return source.where((p) {
      if ((p.status ?? 1) == 0) return false;
      if (q.isEmpty) return true;
      String shop = '';
      final uid = p.freelacerId ?? 0;
      if (uid > 0) {
        for (final s in [..._salonList, ..._localShops]) {
          if (s.uid == uid) {
            shop = s.name ?? '';
            break;
          }
        }
      }
      return _hit(q, [p.name, p.descriptions, shop]);
    }).toList();
  }

  List<SearchIndividualModel> _filterPeople(
      List<SearchIndividualModel> source) {
    final q = searchValue.trim().toLowerCase();
    if (q.isEmpty && !hasSearched && !browsingCatalog) {
      return <SearchIndividualModel>[];
    }
    return source.where((s) {
      if (!_matchesSelectedGender(s.gender, s.genders)) return false;
      if (q.isEmpty && !_extraFilters) return true;
      if (rateSelected && (s.rating ?? 0) + 0.05 < starValue.value) {
        return false;
      }
      final distance = s.distance ?? 0;
      if (distance > 0 &&
          (distance < currentRangeValues.value.start ||
              distance > currentRangeValues.value.end)) {
        return false;
      }
      if (q.isEmpty) return true;
      return _hit(q, [s.name, s.serviceName, s.address]);
    }).toList();
  }

  List<SalonModel> _mergeShops(List<SalonModel> a, List<SalonModel> b) {
    final out = <SalonModel>[...a];
    for (final item in b) {
      final uid = item.uid ?? 0;
      if (uid > 0 && out.any((e) => e.uid == uid)) continue;
      if (uid <= 0 &&
          out.any((e) =>
              (e.name ?? '').toLowerCase() ==
              (item.name ?? '').toLowerCase())) {
        continue;
      }
      out.add(item);
    }
    return out;
  }

  List<SalonModel> _mergeServices(List<SalonModel> a, List<SalonModel> b) {
    final out = <SalonModel>[...a];
    for (final item in b) {
      final sid = item.serviceId ?? item.id ?? 0;
      if (sid > 0 &&
          out.any((e) => (e.serviceId ?? e.id) == sid && e.uid == item.uid)) {
        continue;
      }
      if (sid <= 0 &&
          out.any((e) =>
              (e.serviceName ?? '').toLowerCase() ==
                  (item.serviceName ?? '').toLowerCase() &&
              e.uid == item.uid)) {
        continue;
      }
      out.add(item);
    }
    return out;
  }

  List<SalonModel> get filteredSalonList {
    return _mergeShops(_filterShops(_salonList), _filterShops(_localShops));
  }

  List<SearchIndividualModel> get filteredIndividualList {
    final api = _filterPeople(_individualList);
    final local = _filterPeople(_localFreelancers);
    // Search returns one row per service, so the same freelancer can come
    // back several times: keep one card per uid.
    final out = <SearchIndividualModel>[];
    for (final item in [...api, ...local]) {
      if ((item.uid ?? 0) > 0 && out.any((e) => e.uid == item.uid)) continue;
      out.add(item);
    }
    return out;
  }

  List<SalonModel> get filteredServiceList {
    return _mergeServices(
      _filterServices(_serviceList),
      _filterServices(_localServices),
    );
  }

  List<ProductsListModel> get filteredProductList {
    final out = <ProductsListModel>[];
    for (final item in [
      ..._filterProducts(_productList),
      ..._filterProducts(_localProducts),
    ]) {
      if ((item.id ?? 0) > 0 && out.any((e) => e.id == item.id)) continue;
      out.add(item);
    }
    return out;
  }

  List<BannerModel> _bannerList = <BannerModel>[];
  List<BannerModel> get bannerList => _bannerList;

  String selectedCateId = '';
  String selectedCateName = '';

  String searchValue = '';

  bool isMale = false;
  bool isFemale = false;
  bool isKid = false;
  bool isFamily = false;
  int genderId = 1;

  bool isLoading = false;
  bool isEmptySearchSalon = false;
  bool isEmptySearchFreelancer = false;
  bool isEmptySearchService = false;
  bool hasSearched = false;
  bool browsingCatalog = false;
  bool _catalogLoaded = false;
  bool _catalogRequesting = false;
  bool rateSelected = false;

  var selectedGender = Gender.male.obs;
  var currentRangeValues = const RangeValues(0, 200).obs;
  var currentRangeValuesPrice = const RangeValues(0, 70000).obs;
  var tabID = 0.obs;
  var starValue = 4.0.obs;
  var selectedSortOption = 'Ascending'.obs;
  var isSelected = List<bool>.generate(50, (index) => false).obs;
  var isSelectedCat = List<bool>.generate(50, (index) => false).obs;

  List<FacilitiesModel> chipLabels = [];
  List<String> facilitiesIds = [];
  List<String> selectedcat = [];

  List<String> sortingOptions = [
    'Ascending',
    'Descending',
  ];

  List<CategoriesModel> _categoriesList = <CategoriesModel>[];
  List<CategoriesModel> get categoriesList => _categoriesList;

  // Mode detection
  SearchMode mode = SearchMode.general;
  bool get isCategoryMode => mode == SearchMode.category;
  bool get isGeneralMode => mode == SearchMode.general;

  String title = '';
  UnifiedSearchController({required this.parser});

  @override
  void onInit() {
    super.onInit();

    // Detect mode based on arguments
    if (Get.arguments != null && Get.arguments.length >= 2) {
      // Category mode - has [categoryId, categoryName]
      mode = SearchMode.category;
      selectedCateId = Get.arguments[0].toString();
      selectedCateName = Get.arguments[1].toString();
      selectedcat.add(selectedCateId);

      debugPrint('Mode: Category');
      debugPrint('catID: $selectedCateId');
      debugPrint('catName: $selectedCateName');
    } else {
      // General search mode
      mode = SearchMode.general;
      debugPrint('Mode: General Search');
    }

    title = parser.getAddressName();
    getFacilitiesData();
    getAllCategories();
    getBannerData();
    _seedLocalCatalog();

    if (isCategoryMode) {
      getSearchResultInit();
    } else {
      browsingCatalog = true;
      tabID.value = 0;
      _ensureCatalog();
    }

    update();
  }

  void refreshLocationData() {
    title = parser.getAddressName();
    update();
  }

  void updateGender(Gender? gender) {
    if (gender == null) return;
    final already = (gender == Gender.male && isMale) ||
        (gender == Gender.female && isFemale) ||
        (gender == Gender.kid && isKid) ||
        (gender == Gender.family && isFamily);
    if (already) {
      isMale = false;
      isFemale = false;
      isKid = false;
      isFamily = false;
      genderId = 0;
      selectedGender.value = Gender.male;
      update();
      return;
    }
    selectedGender.value = gender;
    if (selectedGender.value == Gender.male) {
      isMaleSelected(true);
    } else if (selectedGender.value == Gender.female) {
      isFemaleSelected(true);
    } else if (selectedGender.value == Gender.kid) {
      isKidSelected(true);
    } else if (selectedGender.value == Gender.family) {
      isFamilySelected(true);
    }
    update();
  }

  void updateRating(double rating) {
    starValue.value = rating;
    rateSelected = true;
    update();
  }

  void setSearchValue(String value) {
    searchValue = value;
    final q = value.trim();
    if (q.isEmpty) {
      _searchDebounce?.cancel();
      hasSearched = false;
      if (browsingCatalog) {
        update();
        return;
      }
      _salonList = [];
      _individualList = [];
      _serviceList = [];
      _productList = [];
      update();
      return;
    }
    hasSearched = true;
    update();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      getSearchResult(q);
    });
  }

  void selectServiceSuggestion(String name) {
    if (isGeneralMode) tabID.value = 2;
    _searchDebounce?.cancel();
    setSearchValue(name);
    getSearchResult(name.trim());
  }

  searchProducts(
    BuildContext context,
    String query,
  ) {
    searchValue = query.trim();

    if (isCategoryMode) {
      if (searchValue.isEmpty) {
        getSearchResultInit();
        return;
      }
      getSearchResult(searchValue);
      return;
    }

    // General mode: shop / freelancer / service search (API + frontend).
    if (searchValue.isEmpty) {
      _searchDebounce?.cancel();
      hasSearched = false;
      if (browsingCatalog) {
        update();
        return;
      }
      _salonList = [];
      _individualList = [];
      _serviceList = [];
      _productList = [];
      isEmpty = true.obs;
      update();
      return;
    }
    hasSearched = true;
    isEmpty = false.obs;
    update();
    _searchDebounce?.cancel();
    getSearchResult(searchValue);
  }

  void _seedLocalCatalog() {
    if (!Get.isRegistered<HomeController>()) return;
    final home = Get.find<HomeController>();

    for (final s in home.salonList) {
      if (_isRealServiceName(s.serviceName)) {
        _localServices.add(s);
      }
      if (!_localShops.any((e) => e.uid != null && e.uid == s.uid)) {
        _localShops.add(s);
      }
    }
    for (final c in home.categoriesList) {
      final name = (c.name ?? '').trim();
      if (name.isEmpty) continue;
      _localServices.add(SalonModel(
        id: c.id,
        serviceId: c.id,
        serviceName: name,
        name: name,
        cover: c.cover,
        status: 1,
      ));
    }
    for (final p in home.topPartners) {
      final uid = p.uid ?? p.salonId ?? p.id ?? 0;
      if (uid <= 0 || _localShops.any((e) => e.uid == uid)) continue;
      _localShops.add(SalonModel(
        uid: uid,
        name: p.name,
        cover: p.cover,
        address: p.address ?? p.city,
        rating: p.rating,
        totalRating: p.totalRating ?? p.reviewsCount,
        reviewCount: p.reviewsCount,
        distance: p.distance,
        status: 1,
      ));
    }
    for (final i in home.individualList) {
      final uid = i.uid ?? i.id ?? 0;
      if (uid > 0 && _localFreelancers.any((e) => e.uid == uid)) continue;
      final name =
          '${i.userInfo?.firstName ?? ''} ${i.userInfo?.lastName ?? ''}'.trim();
      _localFreelancers.add(SearchIndividualModel(
        uid: i.uid ?? i.id,
        id: i.id,
        name: name.isEmpty ? 'Freelancer' : name,
        cover: i.userInfo?.cover,
        distance: i.distance,
        status: 1,
      ));
    }
    _localProducts = [];
    for (final p in home.productsList) {
      if ((p.id ?? 0) <= 0) continue;
      if (_localProducts.any((e) => e.id == p.id)) continue;
      _localProducts.add(p);
    }
  }

  void toggleChip(int index) {
    isSelected[index] = !isSelected[index];
    if (isSelected[index]) {
      facilitiesIds.add(chipLabels[index].id.toString());
    } else {
      facilitiesIds.remove(chipLabels[index].id.toString());
    }
    print(facilitiesIds);
    update();
  }

  void toggleChipCat(int index) {
    isSelectedCat[index] = !isSelectedCat[index];

    if (isSelectedCat[index]) {
      selectedcat.add(categoriesList[index].id.toString());
    } else {
      selectedcat.remove(categoriesList[index].id.toString());
    }
    print(selectedcat);
    update();
  }

  void updateSortOption(String? newValue) {
    selectedSortOption.value = newValue!;
  }

  void _pickBestTab() {
    if (!isGeneralMode) return;
    final q = searchValue.trim();
    if (q.isEmpty) return;
    final shopNameHit = filteredSalonList.any((s) => _hit(q, [s.name]));
    final serviceHit = filteredServiceList.isNotEmpty;
    final productHit = filteredProductList.isNotEmpty;
    final peopleHit = filteredIndividualList.isNotEmpty;
    if (serviceHit && !shopNameHit) {
      tabID.value = 2;
      return;
    }
    if (productHit && !shopNameHit && !serviceHit && !peopleHit) {
      openProductPage();
      return;
    }
    if (peopleHit && !shopNameHit && !serviceHit) {
      tabID.value = 1;
      return;
    }
    if (shopNameHit) tabID.value = 0;
  }

  void showShopCatalog() {
    if (!isGeneralMode) return;
    _searchDebounce?.cancel();
    searchValue = '';
    searchController.clear();
    hasSearched = false;
    browsingCatalog = true;
    tabID.value = 0;
    _ensureCatalog();
    update();
  }

  void updateTabID(int id) {
    if (isGeneralMode && id == 3) {
      openProductPage();
      return;
    }
    tabID.value = id;
    if (isGeneralMode && id >= 0 && id <= 2) {
      browsingCatalog = true;
      _ensureCatalog();
    }
    update();
  }

  void openProductPage() {
    Get.delete<TopProductsControllrer>(force: true);
    Get.toNamed(AppRouter.getTopProductsRoutes());
  }

  Future<void> _ensureCatalog() async {
    if (_catalogLoaded || _catalogRequesting) return;
    _catalogRequesting = true;
    isLoading = _localShops.isEmpty;
    update();
    _seedLocalCatalog();
    await Future.wait([
      _loadShopCatalog(),
      _loadFreelancerCatalog(),
      _loadHomeCatalog(),
    ]);
    _catalogLoaded = true;
    _catalogRequesting = false;
    isLoading = false;
    update();
  }

  Future<void> _loadShopCatalog() async {
    try {
      final response = await parser.getTopSalon();
      _ingestShops(response.body);
    } catch (e) {
      debugPrint('shop catalog: $e');
    }
  }

  Future<void> _loadFreelancerCatalog() async {
    try {
      final response = await parser.getTopFreelancer();
      _ingestFreelancers(response.body);
    } catch (e) {
      debugPrint('freelancer catalog: $e');
    }
  }

  Future<void> _loadHomeCatalog() async {
    try {
      final response = await parser.getHomeData();
      final map = ApiBody.asMap(response.body) ?? {};
      final data = map['data'];
      final nested = data is Map ? Map<String, dynamic>.from(data) : map;
      _ingestShops(nested['salon'] ?? nested['salons'] ?? map['salon']);
      _ingestFreelancers(
          nested['individual'] ?? nested['freelancers'] ?? map['individual']);
      _ingestServices(nested['services'] ?? map['services']);
    } catch (e) {
      debugPrint('home catalog: $e');
    }
  }

  void _ingestShops(dynamic raw) {
    for (final data in ApiBody.asItemList(raw, keys: const [
      'data',
      'salon',
      'salons',
      'partners',
      'items',
      'result',
      'list',
    ])) {
      try {
        final item = ApiBody.asObject(data);
        if (item == null) continue;
        final shop = SalonModel.fromJson(item);
        if (shop.status == 0) continue;
        final uid = shop.uid ?? 0;
        if ((shop.name ?? '').trim().isEmpty) continue;
        final existing =
            uid > 0 ? _localShops.indexWhere((e) => e.uid == uid) : -1;
        if (existing >= 0) {
          // Home-screen seeds lack gender/duration; prefer the full API row.
          if (_localShops[existing].gender == null && shop.gender != null) {
            _localShops[existing] = shop;
          }
          continue;
        }
        if (uid <= 0 &&
            _localShops.any((e) =>
                (e.name ?? '').toLowerCase() ==
                (shop.name ?? '').toLowerCase())) {
          continue;
        }
        if ((shop.name ?? '').trim().isEmpty) continue;
        _localShops.add(shop);
      } catch (e) {
        debugPrint('skip catalog shop: $e');
      }
    }
  }

  void _ingestFreelancers(dynamic raw) {
    for (final data in ApiBody.asItemList(raw, keys: const [
      'data',
      'individual',
      'individuals',
      'freelancers',
      'items',
      'result',
      'list',
    ])) {
      try {
        final item = ApiBody.asObject(data);
        if (item == null) continue;
        final person = SearchIndividualModel.fromJson(item);
        if ((person.name ?? '').trim().isEmpty ||
            person.name == 'Unknown Name') {
          final info = item['user_info'] ?? item['userInfo'];
          if (info is Map) {
            final name =
                '${info['first_name'] ?? ''} ${info['last_name'] ?? ''}'.trim();
            if (name.isNotEmpty) person.name = name;
            person.cover ??= info['cover']?.toString();
          }
        }
        if (person.status == 0) continue;
        if ((person.name ?? '').trim().isEmpty) continue;
        final existing = (person.uid ?? 0) > 0
            ? _localFreelancers.indexWhere((e) => e.uid == person.uid)
            : -1;
        if (existing >= 0) {
          // Home-screen seeds lack gender/duration; prefer the full API row.
          if (_localFreelancers[existing].gender == null &&
              person.gender != null) {
            _localFreelancers[existing] = person;
          }
          continue;
        }
        _localFreelancers.add(person);
      } catch (e) {
        debugPrint('skip catalog freelancer: $e');
      }
    }
  }

  void _ingestServices(dynamic raw) {
    for (final data in ApiBody.asItemList(raw, keys: const [
      'data',
      'services',
      'service',
      'items',
      'result',
      'list',
    ])) {
      try {
        final item = ApiBody.asObject(data);
        if (item == null) continue;
        final service = SalonModel.fromJson(item);
        if (service.status == 0) continue;
        final name = (service.serviceName ?? service.name ?? '').trim();
        if (name.isEmpty) continue;
        if (_localServices.any((e) =>
            (e.serviceName ?? e.name ?? '').toLowerCase() ==
                name.toLowerCase() &&
            e.uid == service.uid)) {
          continue;
        }
        _localServices.add(service);
      } catch (e) {
        debugPrint('skip catalog service: $e');
      }
    }
  }

  void onBack() {
    var context = Get.context as BuildContext;
    Navigator.of(context).pop(true);
  }

  void onFilter() {
    Get.delete<FilterController>(force: true);
    // Use appropriate filter route based on mode
    if (isCategoryMode) {
      Get.toNamed(AppRouter.getFilterRoutesCat());
    } else {
      Get.toNamed(AppRouter.getFilterRoutes());
    }
  }

  void isKidSelected(bool value) {
    isKid = value;
    isFemale = false;
    isMale = false;
    isFamily = false;
    genderId = 0;
    print('genderid $genderId');
    update();
  }

  void isMaleSelected(bool value) {
    isMale = value;
    isFemale = false;
    isKid = false;
    isFamily = false;
    genderId = 1;
    print('genderid $genderId');
    update();
  }

  void isFemaleSelected(bool value) {
    isFemale = value;
    isFamily = false;
    isKid = false;
    isMale = false;
    genderId = 2;
    print('genderid $genderId');
    update();
  }

  void isFamilySelected(bool value) {
    isFamily = value;
    isFemale = false;
    isKid = false;
    isMale = false;
    genderId = 3;
    print('genderid $genderId');
    update();
  }

  Future<List<String>> fetchAutoCompleteServices(String keyword) async {
    final query = keyword.trim();
    if (query.isEmpty) return [];

    final suggestions = <String>{};

    // Local suggestions from already-loaded shop / freelancer names.
    for (final s in _salonList) {
      final name = (s.name ?? '').trim();
      if (name.isNotEmpty && name.toLowerCase().contains(query.toLowerCase())) {
        suggestions.add(name);
      }
      final service = (s.serviceName ?? '').trim();
      if (service.isNotEmpty &&
          service.toLowerCase().contains(query.toLowerCase())) {
        suggestions.add(service);
      }
    }
    for (final s in _localShops) {
      final name = (s.name ?? '').trim();
      if (name.isNotEmpty && name.toLowerCase().contains(query.toLowerCase())) {
        suggestions.add(name);
      }
    }
    for (final s in _localServices) {
      final service = (s.serviceName ?? s.name ?? '').trim();
      if (service.isNotEmpty &&
          service.toLowerCase().contains(query.toLowerCase())) {
        suggestions.add(service);
      }
    }
    for (final p in [..._productList, ..._localProducts]) {
      final name = (p.name ?? '').trim();
      if (name.isNotEmpty && name.toLowerCase().contains(query.toLowerCase())) {
        suggestions.add(name);
      }
    }
    for (final s in _individualList) {
      final name = (s.name ?? '').trim();
      if (name.isNotEmpty && name.toLowerCase().contains(query.toLowerCase())) {
        suggestions.add(name);
      }
    }
    for (final s in _localFreelancers) {
      final name = (s.name ?? '').trim();
      if (name.isNotEmpty && name.toLowerCase().contains(query.toLowerCase())) {
        suggestions.add(name);
      }
    }

    try {
      final response = await http
          .get(Uri.parse('${AppConstants.fetchAutoCompleteServices}$query'));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) {
          for (final item in decoded) {
            final text = item.toString().trim();
            if (text.isNotEmpty &&
                text.toLowerCase().contains(query.toLowerCase())) {
              suggestions.add(text);
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Autocomplete failed: $e');
    }

    // Also pull live shop/freelancer name matches from search API.
    try {
      final response = await parser.getSearchResult({
        "category": '',
        "rating": '',
        "gender": _genderFilterActive ? genderId : '',
        "distance_from": '0',
        "distance_to": '200',
        "price_start": '0',
        "price_end": '70000',
        "price_sort": selectedSortOption.value,
        "lat": parser.getLat(),
        "lng": parser.getLng(),
        "param": query,
        "facilities": '',
      });
      final map = ApiBody.asMap(response.body);
      if (map != null) {
        for (final data in ApiBody.asItemList(map['partners'] ?? map['salon'],
            keys: const ['partners', 'salon', 'salons', 'data'])) {
          final item = ApiBody.asObject(data);
          final name = item?['name']?.toString().trim() ?? '';
          if (name.isNotEmpty &&
              name.toLowerCase().contains(query.toLowerCase())) {
            suggestions.add(name);
          }
        }
        for (final data in ApiBody.asItemList(
            map['freelancers'] ?? map['individual'],
            keys: const ['freelancers', 'individual', 'individuals', 'data'])) {
          final item = ApiBody.asObject(data);
          final name = item?['name']?.toString().trim() ?? '';
          if (name.isNotEmpty &&
              name.toLowerCase().contains(query.toLowerCase())) {
            suggestions.add(name);
          }
        }
        for (final data in ApiBody.asItemList(map['services'] ?? map['service'],
            keys: const ['services', 'service', 'treatments', 'data'])) {
          final item = ApiBody.asObject(data);
          final name =
              (item?['service_name'] ?? item?['name'] ?? '').toString().trim();
          if (name.isNotEmpty &&
              name.toLowerCase().contains(query.toLowerCase())) {
            suggestions.add(name);
          }
        }
        for (final data in ApiBody.asItemList(map['products'] ?? map['product'],
            keys: const ['products', 'product', 'data'])) {
          final item = ApiBody.asObject(data);
          final name = item?['name']?.toString().trim() ?? '';
          if (name.isNotEmpty &&
              name.toLowerCase().contains(query.toLowerCase())) {
            suggestions.add(name);
          }
        }
      }
    } catch (e) {
      debugPrint('Name autocomplete failed: $e');
    }

    final list = suggestions.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list.take(12).toList();
  }

  Future<void> getSearchResult(String query) async {
    lastSearch = query;
    hasSearched = query.trim().isNotEmpty;
    String rating = starValue.value.toString();
    isEmptySearchFreelancer = false;
    isEmptySearchSalon = false;
    final keepList =
        browsingCatalog && _catalogLoaded && query.trim().isNotEmpty;
    if (!keepList) {
      isLoading = true;
      update();
    }
    String selCat;

    if (selectedcat.isEmpty) {
      selCat = '';
    } else {
      selCat = selectedcat.join(',');
    }
    if (!rateSelected) {
      rating = '';
    }

    print(selCat);
    String facilities = '';

    if (facilitiesIds.isNotEmpty) {
      facilities = facilitiesIds.join(',');
    }

    var param = {
      "category": selCat,
      "rating": rating,
      "gender": _genderFilterActive ? genderId : '',
      "distance_from": currentRangeValues.value.start.round().toString(),
      "distance_to": currentRangeValues.value.end.round().toString(),
      "price_start": currentRangeValuesPrice.value.start.round().toString(),
      "price_end": currentRangeValuesPrice.value.end.round().toString(),
      "price_sort": selectedSortOption.value,
      "lat": parser.getLat(),
      "lng": parser.getLng(),
      "param": query,
      "facilities": facilities,
    };

    debugPrint(
        '[SEARCH_API_PAYLOAD] mode=general lat=${param["lat"]}, lng=${param["lng"]}, query=$query');

    print('lat ${parser.getLat()}');
    print('lng ${parser.getLng()}');

    Response? response;
    try {
      response = await parser.getSearchResult(param);
    } catch (e) {
      debugPrint('Search API failed, using frontend: $e');
    }
    isLoading = false;
    _salonList = [];
    _individualList = [];
    _serviceList = [];
    _productList = [];
    var apiOk = false;
    try {
      apiOk = response != null &&
          (ApiBody.isSuccess(response) || ApiBody.asMap(response.body) != null);
    } catch (_) {
      apiOk = false;
    }
    if (apiOk && response != null) {
      final map = ApiBody.asMap(response.body) ?? {};
      for (final data in ApiBody.asItemList(map['partners'] ?? map['salon'],
          keys: const ['partners', 'salon', 'salons', 'data'])) {
        try {
          final item = ApiBody.asObject(data);
          if (item == null) continue;
          _salonList.add(SalonModel.fromJson(item));
          _flattenPartnerServices(item);
        } catch (e) {
          debugPrint('Skip search salon: $e');
        }
      }
      for (final data in ApiBody.asItemList(
          map['freelancers'] ?? map['individual'],
          keys: const ['freelancers', 'individual', 'individuals', 'data'])) {
        try {
          final item = ApiBody.asObject(data);
          if (item == null) continue;
          _individualList.add(SearchIndividualModel.fromJson(item));
        } catch (e) {
          debugPrint('Skip search freelancer: $e');
        }
      }
      for (final data in ApiBody.asItemList(map['services'] ?? map['service'],
          keys: const ['services', 'service', 'treatments', 'data'])) {
        try {
          final item = ApiBody.asObject(data);
          if (item == null) continue;
          _serviceList.add(SalonModel.fromJson(item));
        } catch (e) {
          debugPrint('Skip search service: $e');
        }
      }
      _ingestProducts(map['products'] ?? map['product']);

      if (isGeneralMode) {
        _salonList.removeWhere((salon) => salon.status == 0);
        _individualList.removeWhere((individual) => individual.status == 0);
        _serviceList.removeWhere((service) => service.status == 0);
      }
      _salonList
          .removeWhere((s) => !_matchesSelectedGender(s.gender, s.genders));
      _individualList
          .removeWhere((s) => !_matchesSelectedGender(s.gender, s.genders));
      _serviceList
          .removeWhere((s) => !_matchesSelectedGender(s.gender, s.genders));
      isEmpty = false.obs;
    } else {
      isEmpty = false.obs;
    }

    await _loadProductMatches(query);

    if (isGeneralMode) {
      _seedLocalCatalog();
    }
    isEmptySearchSalon = filteredSalonList.isEmpty;
    isEmptySearchFreelancer = filteredIndividualList.isEmpty;
    isEmptySearchService = filteredServiceList.isEmpty;
    _pickBestTab();
    if (!apiOk &&
        isEmptySearchSalon &&
        isEmptySearchFreelancer &&
        isEmptySearchService &&
        response != null) {
      ApiChecker.checkApi(response);
    }
    update();
  }

  void getSearchResultInit() async {
    String rating = starValue.value.toString();
    isEmptySearchFreelancer = false;
    isEmptySearchSalon = false;
    isLoading = true;
    update();
    String selCat;

    if (selectedcat.isEmpty) {
      selCat = selectedCateId;
    } else {
      selCat = selectedcat.join(',');
    }
    if (!rateSelected) {
      rating = '';
    }

    print(selCat);
    String facilities = '';

    if (facilitiesIds.isNotEmpty) {
      facilities = facilitiesIds.join(',');
    }

    var param = {
      "category": selCat,
      "rating": rating,
      "gender": _genderFilterActive ? genderId : '',
      "distance_from": currentRangeValues.value.start.round().toString(),
      "distance_to": currentRangeValues.value.end.round().toString(),
      "lat": parser.getLat(),
      "lng": parser.getLng(),
      "facilities": facilities,
    };

    debugPrint(
        '[SEARCH_API_PAYLOAD] mode=category lat=${param["lat"]}, lng=${param["lng"]}, category=$selectedCateId');

    print('lat ${parser.getLat()}');
    print('lng ${parser.getLng()}');

    Response response = await parser.getSearchResult(param);
    isLoading = false;
    _salonList = [];
    _individualList = [];
    if (ApiBody.isSuccess(response) || ApiBody.asMap(response.body) != null) {
      final map = ApiBody.asMap(response.body) ?? {};
      for (final data in ApiBody.asItemList(map['partners'] ?? map['salon'],
          keys: const ['partners', 'salon', 'salons', 'data'])) {
        try {
          final item = ApiBody.asObject(data);
          if (item == null) continue;
          _salonList.add(SalonModel.fromJson(item));
        } catch (e) {
          debugPrint('Skip search salon: $e');
        }
      }
      for (final data in ApiBody.asItemList(
          map['freelancers'] ?? map['individual'],
          keys: const ['freelancers', 'individual', 'individuals', 'data'])) {
        try {
          final item = ApiBody.asObject(data);
          if (item == null) continue;
          _individualList.add(SearchIndividualModel.fromJson(item));
        } catch (e) {
          debugPrint('Skip search freelancer: $e');
        }
      }
      _salonList
          .removeWhere((s) => !_matchesSelectedGender(s.gender, s.genders));
      _individualList
          .removeWhere((s) => !_matchesSelectedGender(s.gender, s.genders));
      isEmptySearchSalon = _salonList.isEmpty;
      isEmptySearchFreelancer = _individualList.isEmpty;
      isEmpty = false.obs;
    } else {
      isEmpty = false.obs;
      isEmptySearchSalon = true;
      isEmptySearchFreelancer = true;
      ApiChecker.checkApi(response);
    }
    update();
  }

  Future<void> getAllCategories() async {
    var response = await parser.getAllCategories();
    _categoriesList = [];
    if (ApiBody.isSuccess(response) || ApiBody.asMap(response.body) != null) {
      final map = ApiBody.asMap(response.body) ?? {};
      for (final data in ApiBody.asItemList(map['data'],
          keys: const ['data', 'categories'])) {
        try {
          final item = ApiBody.asObject(data);
          if (item == null) continue;
          _categoriesList.add(CategoriesModel.fromJson(item));
        } catch (e) {
          debugPrint('Skip search category: $e');
        }
      }
      isSelectedCat =
          List<bool>.generate(categoriesList.length, (index) => false).obs;
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  void genderDialog(BuildContext context) {
    Get.dialog(
      Dialog(
        backgroundColor: const Color.fromARGB(255, 51, 51, 51),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Select Your Type',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Choose a type for more\nrefined search result',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color.fromARGB(255, 194, 160, 61)),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _typeOption(context, 'Male', 'assets/images/male.png',
                      Icons.male, () => isMaleSelected(true)),
                  _typeOption(context, 'Female', 'assets/images/female.png',
                      Icons.female, () => isFemaleSelected(true)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _typeOption(context, 'Kid', 'assets/images/kid.png',
                      Icons.child_care, () => isKidSelected(true)),
                  _typeOption(context, 'Family', 'assets/images/family.jpeg',
                      Icons.family_restroom, () => isFamilySelected(true)),
                ],
              ),
              const SizedBox(height: 16),
              IconButton(
                onPressed: () => Get.back(),
                icon: const Icon(Icons.close, color: Colors.amber),
              ),
            ],
          ),
        ),
      ),
      barrierColor: const Color(0xB8000000),
    );
  }

  Widget _typeOption(
    BuildContext context,
    String label,
    String asset,
    IconData fallback,
    VoidCallback onSelect,
  ) {
    return GestureDetector(
      onTap: () {
        onSelect();
        Get.back();
        if (isCategoryMode || searchValue.isNotEmpty) {
          searchProducts(context, searchValue);
        }
      },
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFC7C6C0), width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              asset,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  Icon(fallback, size: 42, color: Colors.amber),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.bold, color: Colors.amber),
          ),
        ],
      ),
    );
  }

  Future<void> getBannerData() async {
    var param = {"lat": parser.getLat(), "lng": parser.getLng()};
    Response response = await parser.getBannerData(param);
    _bannerList = [];
    if (ApiBody.isSuccess(response) || ApiBody.asMap(response.body) != null) {
      final map = ApiBody.asMap(response.body) ?? {};
      for (final data in ApiBody.asItemList(map['banners'],
          keys: const ['banners', 'data'])) {
        try {
          final item = ApiBody.asObject(data);
          if (item == null) continue;
          _bannerList.add(BannerModel.fromJson(item));
        } catch (e) {
          debugPrint('Skip search banner: $e');
        }
      }
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  Future<void> getFacilitiesData() async {
    Response response = await parser.getFacilitiesData();
    chipLabels = [];
    if (ApiBody.isSuccess(response) || ApiBody.asMap(response.body) != null) {
      final map = ApiBody.asMap(response.body) ?? {};
      for (final data in ApiBody.asItemList(map['data'],
          keys: const ['data', 'facilities'])) {
        try {
          final item = ApiBody.asObject(data);
          if (item == null) continue;
          chipLabels.add(FacilitiesModel.fromJson(item));
        } catch (e) {
          debugPrint('Skip facility: $e');
        }
      }
      isSelected = List<bool>.generate(chipLabels.length, (index) => false).obs;
    } else {
      ApiChecker.checkApi(response);
    }
    update();
  }

  void onBanner(String value, String type) {
    onBack();
    debugPrint(value);
    debugPrint(type);
    final id = int.tryParse(value) ?? 0;
    if (type == '0') {
      Get.delete<UnifiedSearchController>(force: true);
      Get.toNamed(AppRouter.getCategoriesListRoutes(),
          arguments: [value, 'Offers']);
    } else if (type == '1') {
      if (id <= 0) return;
      Get.delete<SpecialistController>(force: true);
      Get.toNamed(AppRouter.getSpecialistRoutes(), arguments: [id]);
    } else if (type == '2') {
      if (id <= 0) return;
      Get.delete<ServicesController>(force: true);
      Get.toNamed(AppRouter.getServicesRoutes(), arguments: [id]);
    } else if (type == '3') {
      Get.find<CategoriesController>().onCategoryExpand(value);
      Get.find<TabsController>().updateTabId(3);
    } else if (type == '4') {
      Get.delete<ProductsDetailsController>(force: true);
      Get.toNamed(AppRouter.getProductsDetailsRoutes(), arguments: [value]);
    } else if (type == '5') {
      if (value.isNotEmpty) launchInBrowser(value);
    }
  }

  Future<void> launchInBrowser(String link) async {
    var url = Uri.parse(link);
    if (!await launchUrl(
      url,
      mode: LaunchMode.externalApplication,
    )) {
      throw '${'Could not launch'.tr} $url';
    }
  }

  void clearFilters() {
    isMale = false;
    isFemale = false;
    isKid = false;
    isFamily = false;
    genderId = 0;
    selectedcat.clear();
    rateSelected = false;
    starValue.value = 4.0;
    selectedSortOption.value = 'Ascending';
    currentRangeValues.value = const RangeValues(1, 20);
    currentRangeValuesPrice.value = const RangeValues(10, 50000);
    facilitiesIds.clear();
    isSelectedCat =
        List<bool>.generate(categoriesList.length, (index) => false).obs;
    isSelected = List<bool>.generate(chipLabels.length, (index) => false).obs;

    Get.snackbar('Filters Cleared', 'All Filters Cleared',
        backgroundColor: Colors.red);
    update();
  }

  void clearData() {
    searchController.clear();
    searchValue = '';
    hasSearched = false;
    _salonList = [];
    _individualList = [];
    _serviceList = [];
    _productList = [];
    isEmpty = true.obs;
    update();
  }

  void _flattenPartnerServices(Map<String, dynamic> partner) {
    final nested = partner['services'] ?? partner['service'];
    if (nested is! List) return;
    final shopName = partner['name']?.toString();
    final shopUid = int.tryParse(partner['uid']?.toString() ?? '') ?? 0;
    final shopCover = partner['cover']?.toString();
    final shopAddress = partner['address']?.toString();
    for (final raw in nested) {
      if (raw is! Map) continue;
      try {
        final map = Map<String, dynamic>.from(raw);
        final serviceTitle = map['service_name'] ?? map['name'] ?? map['title'];
        map['uid'] = map['uid'] ?? shopUid;
        map['service_name'] = serviceTitle;
        map['name'] = map['shop_name'] ?? map['salon_name'] ?? shopName;
        map['cover'] = map['cover'] ?? shopCover;
        map['address'] = map['address'] ?? shopAddress;
        _serviceList.add(SalonModel.fromJson(map));
      } catch (e) {
        debugPrint('Skip nested service: $e');
      }
    }
  }

  void _ingestProducts(dynamic raw) {
    for (final data in ApiBody.asItemList(raw, keys: const [
      'products',
      'data',
      'items',
      'result',
      'list',
    ])) {
      try {
        final item = ApiBody.asObject(data);
        if (item == null) continue;
        final product = ProductsListModel.fromJson(item);
        if ((product.id ?? 0) <= 0) continue;
        if (_productList.any((e) => e.id == product.id)) continue;
        _productList.add(product);
      } catch (e) {
        debugPrint('Skip search product: $e');
      }
    }
  }

  Future<void> _loadProductMatches(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    try {
      final response = await parser.searchProducts(q);
      _ingestProducts(response.body);
    } catch (e) {
      debugPrint('product search: $e');
    }
  }

  void onProduct(int id) {
    Get.delete<ProductsDetailsController>(force: true);
    Get.toNamed(AppRouter.getProductsDetailsRoutes(), arguments: [id]);
  }

  void onServices(int uid) {
    Get.delete<ServicesController>(force: true);
    Get.toNamed(AppRouter.getServicesRoutes(), arguments: [uid]);
  }

  void onServiceResult(SalonModel s) {
    if ((s.uid ?? 0) > 0) {
      onServices(s.uid ?? 0);
      return;
    }
    final cateId = s.serviceId ?? s.id ?? 0;
    if (cateId > 0) {
      Get.toNamed(
        AppRouter.getCategoriesListRoutes(),
        arguments: [cateId.toString(), s.serviceName ?? s.name ?? 'Services'],
      );
    }
  }

  void onSpecialist(int uid) {
    Get.delete<SpecialistController>(force: true);
    Get.toNamed(AppRouter.getSpecialistRoutes(), arguments: [uid]);
  }

  @override
  void onClose() {
    _searchDebounce?.cancel();
    super.onClose();
  }
}
