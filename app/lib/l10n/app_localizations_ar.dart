// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'متتبع العادات';

  @override
  String get today => 'اليوم';

  @override
  String get newHabit => 'عادة جديدة';

  @override
  String get editHabit => 'تعديل العادة';

  @override
  String get dailyLog => 'سجل اليوم';

  @override
  String get stats => 'الإحصاءات';

  @override
  String get more => 'المزيد';

  @override
  String get goals => 'الأهداف';

  @override
  String get focusTimer => 'مؤقت التركيز';

  @override
  String get journal => 'المفكرة';

  @override
  String get archivedHabits => 'العادات المؤرشفة';

  @override
  String get account => 'الحساب';

  @override
  String get syncConflicts => 'تعارضات المزامنة';

  @override
  String get reorder => 'إعادة الترتيب';

  @override
  String get done => 'تم';

  @override
  String get all => 'الكل';

  @override
  String get noHabitsYet => 'لا توجد عادات بعد';

  @override
  String get noHabitsBody =>
      'أضف أول عادة أو هدف دراسي.\nيُحفظ على هذا الجهاز حتى بدون إنترنت.';

  @override
  String doneOfTotal(int done, int total) {
    return '$done من $total مكتملة';
  }

  @override
  String dayStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count يوم متتالٍ',
      many: '$count يومًا متتاليًا',
      few: '$count أيام متتالية',
      two: 'يومان متتاليان',
      one: 'يوم متتالٍ',
      zero: 'لا أيام متتالية',
    );
    return '$_temp0';
  }

  @override
  String weekStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أسبوع متتالٍ',
      many: '$count أسبوعًا متتاليًا',
      few: '$count أسابيع متتالية',
      two: 'أسبوعان متتاليان',
      one: 'أسبوع متتالٍ',
      zero: 'لا أسابيع متتالية',
    );
    return '$_temp0';
  }

  @override
  String timesAWeek(int n) {
    return '$n× أسبوعيًا';
  }

  @override
  String thisWeekProgress(int done, int total) {
    return '$done/$total هذا الأسبوع';
  }

  @override
  String get skipToday => 'تخطي اليوم';

  @override
  String get removeSkip => 'إلغاء تخطي اليوم';

  @override
  String get skipHint => 'اليوم المتخطى لا يكسر سلسلتك';

  @override
  String get archiveHabit => 'أرشفة العادة';

  @override
  String get skipped => 'متخطى';

  @override
  String get markDone => 'تحديد كمنجز';

  @override
  String get markNotDone => 'تحديد كغير منجز';

  @override
  String habitDone(String name) {
    return 'تم إنجاز $name';
  }

  @override
  String habitNotDone(String name) {
    return '$name غير منجز';
  }

  @override
  String get undo => 'تراجع';

  @override
  String get name => 'الاسم';

  @override
  String get nameHint => 'مثال: دراسة الخوارزميات';

  @override
  String get nameRequired => 'أدخل اسمًا';

  @override
  String get descriptionOptional => 'الوصف (اختياري)';

  @override
  String get categoryOptional => 'الفئة (اختياري)';

  @override
  String get howTrack => 'كيف تريد تتبعها؟';

  @override
  String get kindDone => 'منجز';

  @override
  String get kindCount => 'عدّاد';

  @override
  String get kindMinutes => 'دقائق';

  @override
  String get dailyTarget => 'الهدف اليومي';

  @override
  String get dailyTargetMinutes => 'الهدف اليومي (دقائق)';

  @override
  String get unit => 'الوحدة';

  @override
  String get repeat => 'التكرار';

  @override
  String get scheduleDaily => 'كل يوم';

  @override
  String get scheduleWeekdays => 'الاثنين–الجمعة';

  @override
  String get scheduleDays => 'أيام';

  @override
  String get scheduleWeekly => 'أسبوعي';

  @override
  String timesAWeekAnyDays(int n) {
    return '$n مرات أسبوعيًا، في أي يوم';
  }

  @override
  String get dailyReminder => 'تذكير يومي';

  @override
  String get off => 'متوقف';

  @override
  String everyDayAt(String time) {
    return 'كل يوم في $time';
  }

  @override
  String get changeTime => 'تغيير الوقت';

  @override
  String get colour => 'اللون';

  @override
  String get createHabit => 'إنشاء العادة';

  @override
  String get saveChanges => 'حفظ التغييرات';

  @override
  String get reminderBody => 'حان وقت عادتك';

  @override
  String get notificationsOff => 'الإشعارات متوقفة، لم يتم ضبط تذكير.';

  @override
  String get deleteHabitTitle => 'حذف العادة؟';

  @override
  String get deleteHabitBody =>
      'سيُحذف سجلها أيضًا، وتتم مزامنة ذلك مع أجهزتك الأخرى. أرشفها بدلًا من ذلك للاحتفاظ بالسجل.';

  @override
  String get cancel => 'إلغاء';

  @override
  String get delete => 'حذف';

  @override
  String get archive => 'أرشفة';

  @override
  String get unarchive => 'إلغاء الأرشفة';

  @override
  String get appearance => 'المظهر';

  @override
  String get themeSystem => 'النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get language => 'اللغة';

  @override
  String get languageSystem => 'لغة النظام';

  @override
  String get yourData => 'بياناتك';

  @override
  String get copyJson => 'نسخ كل البيانات بصيغة JSON';

  @override
  String get copiedToClipboard => 'تم النسخ إلى الحافظة';

  @override
  String get shareJson => 'مشاركة JSON';

  @override
  String get shareCsv => 'مشاركة CSV';

  @override
  String get signInToSync => 'سجّل الدخول للمزامنة';

  @override
  String get createAccount => 'إنشاء حساب';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get alreadyHaveAccount => 'لدي حساب بالفعل';

  @override
  String get syncIsOn => 'المزامنة مفعّلة';

  @override
  String get syncIsOnBody => 'عاداتك محفوظة ومتزامنة بين أجهزتك.';

  @override
  String get signOutKeep => 'تسجيل الخروج (مع إبقاء البيانات على هذا الجهاز)';

  @override
  String get email => 'البريد الإلكتروني';

  @override
  String get password => 'كلمة المرور (8 أحرف على الأقل)';

  @override
  String get optionalAccount => 'اختياري. كل شيء يعمل بدون إنترنت ودون حساب.';

  @override
  String get last7Days => 'آخر 7 أيام';

  @override
  String get last30Days => 'آخر 30 يومًا';

  @override
  String overallCompletion(int days) {
    return 'نسبة الإنجاز الإجمالية خلال آخر $days يومًا';
  }

  @override
  String get addHabitForStats => 'أضف عادة لترى الإحصاءات.';

  @override
  String get thisWeek => 'هذا الأسبوع';

  @override
  String get last12Weeks => 'آخر 12 أسبوعًا';

  @override
  String get milestones => 'الإنجازات';

  @override
  String milestonesEarned(int earned, int total) {
    return 'تم الحصول على $earned من $total. اضغط مطولًا على الشارة لمعرفة الطريقة.';
  }

  @override
  String get noScheduledDays => 'لا توجد أيام مجدولة بعد';

  @override
  String percentCompleted(int percent) {
    return '$percent٪ مكتمل';
  }

  @override
  String get nothingArchived => 'لا شيء مؤرشف.';

  @override
  String get restore => 'استعادة';

  @override
  String get noGoalsYet =>
      'لا أهداف بعد. هدف مثل «قراءة 20 فصلًا قبل مارس» يتقدّم مع عادتك.';

  @override
  String get newGoal => 'هدف جديد';

  @override
  String get start => 'ابدأ';

  @override
  String get stop => 'إيقاف';

  @override
  String get navToday => 'اليوم';

  @override
  String get navInsights => 'التحليلات';

  @override
  String get navStudy => 'الدراسة';

  @override
  String get navGoals => 'الأهداف';

  @override
  String get navProfile => 'الملف';

  @override
  String get greetMorning => 'صباح الخير';

  @override
  String get greetAfternoon => 'مساء الخير';

  @override
  String get greetEvening => 'مساء الخير';

  @override
  String get allDoneToday => 'أنجزت كل شيء اليوم. عمل رائع!';

  @override
  String get quote0 => 'خطوات صغيرة كل يوم.';

  @override
  String get quote1 => 'الاستمرارية تتفوق على الشدة.';

  @override
  String get quote2 => 'احضر، والباقي يأتي.';

  @override
  String get quote3 => 'لا تكسر السلسلة.';

  @override
  String get quote4 => 'عادة واحدة في كل مرة.';

  @override
  String get quote5 => 'التقدم لا الكمال.';

  @override
  String get quote6 => 'أنت ما تفعله باستمرار.';

  @override
  String bestStreakPill(int n) {
    return 'أفضل سلسلة $n';
  }

  @override
  String levelPill(int n) {
    return 'المستوى $n';
  }

  @override
  String xpToNext(int done, int total, int next) {
    return '$done/$total نقطة خبرة للمستوى $next';
  }

  @override
  String get moodQuestion => 'كيف تشعر اليوم؟';

  @override
  String get mood1 => 'سيئ جدًا';

  @override
  String get mood2 => 'منخفض';

  @override
  String get mood3 => 'عادي';

  @override
  String get mood4 => 'جيد';

  @override
  String get mood5 => 'ممتاز';

  @override
  String get moodLast14 => 'المزاج (آخر 14 يومًا)';

  @override
  String get studyBySubject => 'وقت الدراسة حسب المادة';

  @override
  String afterHabit(String name) {
    return 'بعد $name';
  }

  @override
  String minutesShort(int n) {
    return '$n د';
  }
}
