import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Current language: 'ar' or 'en'. Changing it rebuilds the whole app.
final ValueNotifier<String> lang = ValueNotifier<String>('ar');

const _arabCountries = {'EG', 'SA', 'AE', 'KW', 'QA', 'BH', 'OM', 'JO', 'LB', 'SY', 'IQ', 'YE', 'PS', 'LY', 'TN', 'DZ', 'MA', 'SD', 'MR', 'SO', 'DJ', 'KM'};

/// Saved choice first; otherwise Arabic for devices in an Arab country (or set to Arabic), English elsewhere.
Future<void> initLang() async {
  try {
    final sp = await SharedPreferences.getInstance();
    final saved = sp.getString('lang');
    if (saved == 'ar' || saved == 'en') {
      lang.value = saved!;
      return;
    }
    // Arabic by default; English only when the device is clearly outside the Arab world and not set to Arabic.
    final loc = WidgetsBinding.instance.platformDispatcher.locale;
    final cc = (loc.countryCode ?? '').toUpperCase();
    final arabHere = loc.languageCode == 'ar' || cc.isEmpty || _arabCountries.contains(cc);
    lang.value = arabHere ? 'ar' : 'en';
  } catch (_) {}
}

Future<void> setLang(String l) async {
  lang.value = l;
  try {
    (await SharedPreferences.getInstance()).setString('lang', l);
  } catch (_) {}
}
bool get isAr => lang.value == 'ar';

const _s = <String, Map<String, String>>{
  'ar': {
    'app': 'ثابت',
    'tagline': 'برنامج ثابت اللغوي',
    'user': 'اسم المستخدم',
    'pass': 'كلمة المرور',
    'login': 'تسجيل الدخول',
    'placement': 'اختبار تحديد المستوى',
    'wrong': 'اسم المستخدم أو كلمة المرور غير صحيحة.',
    'rate': 'محاولات كتير. استنى شوية وجرّب تاني.',
    'net': 'مفيش اتصال بالإنترنت.',
    'server': 'مشكلة في السيرفر. جرّب تاني.',
    'blocked': 'الحساب مش متاح دلوقتي. كلّم مدربك.',
    'empty': 'اكتب اسم المستخدم وكلمة المرور.',
    'hello': 'أهلًا',
    'search': 'ابحث عن زرار…',
    'sec_train': 'البرنامج التدريبي',
    'sec_gen': 'خدمات لغوية عامة',
    'soon': 'الشاشة دي لسه في التجهيز.',
    'logout': 'تسجيل الخروج',
    'i_compass': 'البوصلة',
    'i_dash': 'العلامات الحيوية',
    'i_ydict': 'قاموسك',
    'i_res': 'الموارد',
    'i_dict': 'مساعد الإملاء',
    'i_mirror': 'غرفة المماراة',
    'i_space': 'المساحة الحرة',
    'i_library': 'مكتبة الوسائط',
    'i_passist': 'مساعد النطق',
    'i_translate': 'الترجمة',
    'none': 'مفيش نتيجة.',
    'admin_title': 'لوحة الإدارة',
    'students': 'الطلبة',
    'not_staff': 'الحساب ده مش مصرّح له بالإدارة.',
    'upd_title': 'نسخة جديدة متاحة',
    'upd_body': 'فيه تحديث للتطبيق. هينزل ويتثبّت فوق النسخة الحالية، وبياناتك تفضل زي ما هي.',
    'upd_now': 'حدّث الآن',
    'upd_later': 'بعدين',
    'upd_no': 'مش مهتم',
    'upd_badge': 'نسخة جديدة · اضغط',
    'upd_installing': 'جاري التثبيت…',
    'upd_fail': 'التحديث ما كملش. جرّب تاني.',
    'ready': 'جاهز',
    'welcome_in': 'مرحبًا بك في',
    'slogan': 'رفيقك في النجاح',
    'login_title': 'تسجيل الدخول',
    'login_sub': 'أتريد أن تكمل من حيث توقفت؟',
    'enter': 'دخول',
    'not_us': 'لست واحدًا منا بعد؟',
    'be_us': 'كن واحدًا منا',
    'peek': 'ألقِ نظرة كضيف',
    'greet_m': 'صباح الخير',
    'greet_e': 'مساء الخير',
    'how': 'كيف أستطيع مساعدتك اليوم؟',
    'ph': 'أين كلماتي المحفوظة؟',
    'grp': 'الخدمات اللغوية',
    'home': 'الرئيسية',
    'langname': 'English',
    'reviews': 'آراء المتدربين',
    'remember_q': 'تحب نفتكرك؟',
    'remember_sub': 'هتفضل مسجّل دخول لحد ما تعمل تسجيل خروج.',
    'remember_yes': 'أيوه، افتكرني',
    'remember_no': 'لأ',
    'last_user': 'آخر يوزر',
    'mfa_title': 'كود التحقق',
    'mfa_sub': 'افتح Google Authenticator واكتب الكود (6 أرقام).',
    'bad_code': 'الكود غلط. جرّب تاني.',
    'tab_overall': 'نظرة عامة',
    'tab_open': 'المفتوح',
    'tab_timeline': 'الجدول الزمني',
    'stat_total': 'إجمالي الطلبة',
    'stat_active': 'النشطون',
    'role_admin': 'مدير',
    'role_trainer': 'مدرّب',
    'pick_card': 'اختر بطاقة',
    'pw_en': 'كلمة المرور بالإنجليزية فقط. غيّر لغة الكيبورد.',
    'close': 'إغلاق',
    'back_home': 'العودة للرئيسية',
  },
  'en': {
    'app': 'Thabit',
    'tagline': 'Thabit language program',
    'user': 'Username',
    'pass': 'Password',
    'login': 'Log in',
    'placement': 'Placement test',
    'wrong': 'Wrong username or password.',
    'rate': 'Too many attempts. Wait a bit and try again.',
    'net': 'No internet connection.',
    'server': 'Server problem. Try again.',
    'blocked': 'This account is not available right now. Talk to your trainer.',
    'empty': 'Enter your username and password.',
    'hello': 'Hello',
    'search': 'Search for a button…',
    'sec_train': 'Training Program',
    'sec_gen': 'General Linguistic Services',
    'soon': 'This screen is not built yet.',
    'logout': 'Log out',
    'i_compass': 'Compass',
    'i_dash': 'Vital Signs',
    'i_ydict': 'Your Dictionary',
    'i_res': 'Resources',
    'i_dict': 'Dictation Assistant',
    'i_mirror': 'Mirroring Room',
    'i_space': 'Free Space',
    'i_library': 'Media Library',
    'i_passist': 'Pronunciation Assistant',
    'i_translate': 'Translation',
    'none': 'No results.',
    'admin_title': 'Admin panel',
    'students': 'Students',
    'not_staff': 'This account has no admin access.',
    'upd_title': 'New version available',
    'upd_body': 'An update is ready. It installs over the current app and keeps your data.',
    'upd_now': 'Update now',
    'upd_later': 'Later',
    'upd_no': 'Not interested',
    'upd_badge': 'New version · tap',
    'upd_installing': 'Installing…',
    'upd_fail': 'The update did not finish. Try again.',
    'ready': 'Ready',
    'welcome_in': 'Welcome to',
    'slogan': 'Your companion to success',
    'login_title': 'Log in',
    'login_sub': 'Want to continue where you left off?',
    'enter': 'Log in',
    'not_us': 'Not one of us yet?',
    'be_us': 'Be one of us',
    'peek': 'Take a peek as a guest',
    'greet_m': 'Good morning',
    'greet_e': 'Good evening',
    'how': 'How can I help you today?',
    'ph': 'Where are my saved words?',
    'grp': 'Linguistic Services',
    'home': 'Home',
    'langname': 'العربية',
    'reviews': 'Trainee reviews',
    'remember_q': 'Would you like us to remember you?',
    'remember_sub': 'You will stay signed in until you sign out.',
    'remember_yes': 'Yes, remember me',
    'remember_no': 'No',
    'last_user': 'Last user',
    'mfa_title': 'Verification code',
    'mfa_sub': 'Open Google Authenticator and enter the 6-digit code.',
    'bad_code': 'Wrong code. Try again.',
    'tab_overall': 'Overall',
    'tab_open': 'Open',
    'tab_timeline': 'Timeline',
    'stat_total': 'Total students',
    'stat_active': 'Active',
    'role_admin': 'Admin',
    'role_trainer': 'Trainer',
    'pick_card': 'Pick a card',
    'pw_en': 'Passwords are English only. Switch your keyboard to English.',
    'close': 'Close',
    'back_home': 'Back to Home',
  },
};

String t(String k) => _s[lang.value]?[k] ?? k;
