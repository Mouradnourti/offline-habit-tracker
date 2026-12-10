import 'package:flutter/widgets.dart';

/// Translations for the newer screens (Study, Homework, Grades, Timetable,
/// Challenges, Achievements). English is the key and the fallback; French and
/// Arabic are looked up by language code. Strings with numbers stay English.
String tr(BuildContext context, String en) {
  final code = Localizations.localeOf(context).languageCode;
  final t = _extra[en];
  if (t == null) return en;
  return switch (code) { 'fr' => t.$1, 'ar' => t.$2, _ => en };
}

/// Exposed for tests: every English key that has both translations.
Map<String, (String, String)> get extraTranslations => _extra;

const _extra = <String, (String, String)>{
  'Plan my day': ('Planifier ma journée', 'خطّط ليومي'),
  'Study blocks fitted around your classes.':
      ('Des créneaux d’étude placés entre vos cours.', 'فترات دراسة موزعة بين حصصك.'),
  'Streak reminder': ('Rappel de série', 'تذكير السلسلة'),
  'Export flashcards': ('Exporter les cartes', 'تصدير البطاقات'),
  'Export grades': ('Exporter les notes', 'تصدير العلامات'),
  'Study': ('Étudier', 'الدراسة'),
  'Timetable': ('Emploi du temps', 'الجدول الدراسي'),
  'Add your weekly classes.': ('Ajoutez vos cours de la semaine.', 'أضف حصصك الأسبوعية.'),
  'Grades': ('Notes', 'العلامات'),
  'Track your marks and averages.': ('Suivez vos notes et moyennes.', 'تابع علاماتك ومعدلاتك.'),
  'Homework': ('Devoirs', 'الواجبات'),
  'Keep track of assignments and due dates.':
      ('Suivez vos devoirs et leurs dates limites.', 'تابع واجباتك ومواعيد تسليمها.'),
  'Study history': ('Historique d’étude', 'سجل الدراسة'),
  'What you studied, day by day.': ('Ce que vous avez étudié, jour par jour.', 'ما درسته يومًا بيوم.'),
  'Exams': ('Examens', 'الامتحانات'),
  'Add exam': ('Ajouter un examen', 'إضافة امتحان'),
  'Flashcards': ('Cartes mémoire', 'البطاقات التعليمية'),
  'Add card': ('Ajouter une carte', 'إضافة بطاقة'),
  'Import': ('Importer', 'استيراد'),
  'Import flashcards': ('Importer des cartes', 'استيراد بطاقات'),
  'Flashcard stats': ('Statistiques des cartes', 'إحصاءات البطاقات'),
  'Cram': ('Révision intensive', 'مراجعة مكثفة'),
  'Review': ('Réviser', 'مراجعة'),
  'Start review': ('Commencer la révision', 'ابدأ المراجعة'),
  'Show answer': ('Voir la réponse', 'أظهر الإجابة'),
  'Add class': ('Ajouter un cours', 'إضافة حصة'),
  'Add mark': ('Ajouter une note', 'إضافة علامة'),
  'Add': ('Ajouter', 'إضافة'),
  'Save': ('Enregistrer', 'حفظ'),
  'Save and add another': ('Enregistrer et en ajouter une autre', 'احفظ وأضف أخرى'),
  'Cancel': ('Annuler', 'إلغاء'),
  'Done': ('Terminé', 'تم'),
  'Start': ('Commencer', 'ابدأ'),
  'Starts': ('Début', 'البداية'),
  'Ends': ('Fin', 'النهاية'),
  'Due': ('Échéance', 'موعد التسليم'),
  'Priority': ('Priorité', 'الأولوية'),
  'Low': ('Faible', 'منخفضة'),
  'Medium': ('Moyenne', 'متوسطة'),
  'High': ('Haute', 'عالية'),
  'Tap to choose': ('Appuyez pour choisir', 'اضغط للاختيار'),
  'Remind me': ('Me rappeler', 'ذكّرني'),
  'Challenges': ('Défis', 'التحديات'),
  'Your challenges': ('Vos défis', 'تحدياتك'),
  'Join a challenge': ('Rejoindre un défi', 'انضم إلى تحدٍّ'),
  'Joined': ('Inscrit', 'منضم'),
  'Achievements': ('Succès', 'الإنجازات'),
  'Habit Tracker Pro': ('Habit Tracker Pro', 'Habit Tracker Pro'),
  'New assignment': ('Nouveau devoir', 'واجب جديد'),
  'Edit assignment': ('Modifier le devoir', 'تعديل الواجب'),
  'What do you need to do?': ('Que devez-vous faire ?', 'ماذا عليك أن تفعل؟'),
  'Subject (optional)': ('Matière (facultatif)', 'المادة (اختياري)'),
  'Last 7 days': ('7 derniers jours', 'آخر 7 أيام'),
  'Today': ('Aujourd’hui', 'اليوم'),
  'Weekly summary': ('Bilan hebdomadaire', 'الملخص الأسبوعي'),
  'A reminder on Sunday evenings': ('Un rappel le dimanche soir', 'تذكير مساء الأحد'),
  'No cards yet': ('Aucune carte', 'لا توجد بطاقات'),
  'Add your first flashcard below.': ('Ajoutez votre première carte ci-dessous.', 'أضف أول بطاقة أدناه.'),
  'Flashcard stats ': ('Statistiques des cartes', 'إحصاءات البطاقات'),
  'Hardest cards': ('Cartes les plus difficiles', 'أصعب البطاقات'),
  'Add flashcards to see your stats.':
      ('Ajoutez des cartes pour voir vos statistiques.', 'أضف بطاقات لترى إحصاءاتك.'),
  'New': ('Nouvelles', 'جديدة'),
  'Learning': ('En cours', 'قيد التعلم'),
  'Mature': ('Acquises', 'متقنة'),
  'Due today': ('À réviser', 'مستحقة اليوم'),
  'Total': ('Total', 'المجموع'),
  'Add an exam date and how many hours you want to study. You get a daily target that adapts as the days pass.':
      ('Ajoutez la date d’un examen et le nombre d’heures à étudier. Vous obtenez un objectif quotidien qui s’adapte au fil des jours.',
          'أضف تاريخ الامتحان وعدد ساعات الدراسة. ستحصل على هدف يومي يتكيّف مع مرور الأيام.'),
  'Make cards for anything you need to remember. The app shows each one again just before you would forget it.':
      ('Créez des cartes pour tout ce que vous devez retenir. L’appli vous les montre juste avant que vous les oubliiez.',
          'أنشئ بطاقات لكل ما تحتاج إلى تذكره. يعرضها التطبيق من جديد قبل أن تنساها.'),
};
