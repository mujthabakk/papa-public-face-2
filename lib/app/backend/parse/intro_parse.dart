/*Papabear*/
import 'package:salon_user/app/backend/api/api.dart';
import 'package:salon_user/app/helper/shared_pref.dart';

class IntroParser {
  final SharedPreferencesManager sharedPreferencesManager;
  final ApiService apiService;

  IntroParser(
      {required this.apiService, required this.sharedPreferencesManager});

  void saveLanguage(String code) {
    sharedPreferencesManager.putString('language', code);
  }

  bool hasSeenOnboarding() {
    return sharedPreferencesManager.getBool('intro_completed');
  }

  void saveWelcome(bool value) {
    sharedPreferencesManager.putBool('intro_completed', value);
    sharedPreferencesManager.putBool('welcome', value);
  }
}
