// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Suivi d\'habitudes';

  @override
  String get today => 'Aujourd\'hui';

  @override
  String get newHabit => 'Nouvelle habitude';

  @override
  String get editHabit => 'Modifier l\'habitude';

  @override
  String get dailyLog => 'Journal du jour';

  @override
  String get stats => 'Statistiques';

  @override
  String get more => 'Plus';

  @override
  String get goals => 'Objectifs';

  @override
  String get focusTimer => 'Minuteur de concentration';

  @override
  String get journal => 'Carnet';

  @override
  String get archivedHabits => 'Habitudes archivées';

  @override
  String get account => 'Compte';

  @override
  String get syncConflicts => 'Conflits de synchronisation';

  @override
  String get reorder => 'Réorganiser';

  @override
  String get done => 'Terminé';

  @override
  String get all => 'Toutes';

  @override
  String get noHabitsYet => 'Aucune habitude';

  @override
  String get noHabitsBody =>
      'Ajoutez votre première habitude ou objectif d\'étude.\nElle est enregistrée sur cet appareil, même hors ligne.';

  @override
  String doneOfTotal(int done, int total) {
    return '$done sur $total faites';
  }

  @override
  String dayStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jours de série',
      one: '$count jour de série',
      zero: '0 jour de série',
    );
    return '$_temp0';
  }

  @override
  String weekStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count semaines de série',
      one: '$count semaine de série',
      zero: '0 semaine de série',
    );
    return '$_temp0';
  }

  @override
  String timesAWeek(int n) {
    return '$n× par semaine';
  }

  @override
  String thisWeekProgress(int done, int total) {
    return '$done/$total cette semaine';
  }

  @override
  String get skipToday => 'Passer aujourd\'hui';

  @override
  String get removeSkip => 'Annuler le passage d\'aujourd\'hui';

  @override
  String get skipHint => 'Un jour passé ne casse pas votre série';

  @override
  String get archiveHabit => 'Archiver l\'habitude';

  @override
  String get skipped => 'Passé';

  @override
  String get markDone => 'Marquer comme fait';

  @override
  String get markNotDone => 'Marquer comme non fait';

  @override
  String habitDone(String name) {
    return '$name fait';
  }

  @override
  String habitNotDone(String name) {
    return '$name marqué non fait';
  }

  @override
  String get undo => 'Annuler';

  @override
  String get name => 'Nom';

  @override
  String get nameHint => 'ex. Étudier les algorithmes';

  @override
  String get nameRequired => 'Donnez-lui un nom';

  @override
  String get descriptionOptional => 'Description (facultatif)';

  @override
  String get categoryOptional => 'Catégorie (facultatif)';

  @override
  String get howTrack => 'Comment la suivre ?';

  @override
  String get kindDone => 'Fait';

  @override
  String get kindCount => 'Compteur';

  @override
  String get kindMinutes => 'Minutes';

  @override
  String get dailyTarget => 'Objectif quotidien';

  @override
  String get dailyTargetMinutes => 'Objectif quotidien (minutes)';

  @override
  String get unit => 'Unité';

  @override
  String get repeat => 'Répétition';

  @override
  String get scheduleDaily => 'Chaque jour';

  @override
  String get scheduleWeekdays => 'Lun–Ven';

  @override
  String get scheduleDays => 'Jours';

  @override
  String get scheduleWeekly => 'Hebdo';

  @override
  String timesAWeekAnyDays(int n) {
    return '$n fois par semaine, n\'importe quels jours';
  }

  @override
  String get dailyReminder => 'Rappel quotidien';

  @override
  String get off => 'Désactivé';

  @override
  String everyDayAt(String time) {
    return 'Chaque jour à $time';
  }

  @override
  String get changeTime => 'Changer l\'heure';

  @override
  String get colour => 'Couleur';

  @override
  String get createHabit => 'Créer l\'habitude';

  @override
  String get saveChanges => 'Enregistrer';

  @override
  String get reminderBody => 'C\'est l\'heure de votre habitude';

  @override
  String get notificationsOff =>
      'Les notifications sont désactivées, aucun rappel n\'a été défini.';

  @override
  String get deleteHabitTitle => 'Supprimer l\'habitude ?';

  @override
  String get deleteHabitBody =>
      'Son historique est aussi supprimé. Cela se synchronise avec vos autres appareils. Archivez-la plutôt pour garder l\'historique.';

  @override
  String get cancel => 'Annuler';

  @override
  String get delete => 'Supprimer';

  @override
  String get archive => 'Archiver';

  @override
  String get unarchive => 'Désarchiver';

  @override
  String get appearance => 'Apparence';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get language => 'Langue';

  @override
  String get languageSystem => 'Langue du système';

  @override
  String get yourData => 'Vos données';

  @override
  String get copyJson => 'Copier toutes les données en JSON';

  @override
  String get copiedToClipboard => 'Copié dans le presse-papiers';

  @override
  String get shareJson => 'Partager en JSON';

  @override
  String get shareCsv => 'Partager en CSV';

  @override
  String get signInToSync => 'Connectez-vous pour synchroniser';

  @override
  String get createAccount => 'Créer un compte';

  @override
  String get signIn => 'Se connecter';

  @override
  String get alreadyHaveAccount => 'J\'ai déjà un compte';

  @override
  String get syncIsOn => 'Synchronisation activée';

  @override
  String get syncIsOnBody =>
      'Vos habitudes sont sauvegardées et partagées entre vos appareils.';

  @override
  String get signOutKeep =>
      'Se déconnecter (garde les données sur cet appareil)';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Mot de passe (8 caractères min.)';

  @override
  String get optionalAccount =>
      'Facultatif. Tout fonctionne hors ligne sans compte.';

  @override
  String get last7Days => '7 derniers jours';

  @override
  String get last30Days => '30 derniers jours';

  @override
  String overallCompletion(int days) {
    return 'taux de réussite global sur les $days derniers jours';
  }

  @override
  String get addHabitForStats =>
      'Ajoutez une habitude pour voir les statistiques.';

  @override
  String get thisWeek => 'Cette semaine';

  @override
  String get last12Weeks => '12 dernières semaines';

  @override
  String get milestones => 'Étapes';

  @override
  String milestonesEarned(int earned, int total) {
    return '$earned sur $total obtenues. Appui long sur un badge pour voir comment.';
  }

  @override
  String get noScheduledDays => 'Aucun jour prévu pour l\'instant';

  @override
  String percentCompleted(int percent) {
    return '$percent % réalisé';
  }

  @override
  String get nothingArchived => 'Rien d\'archivé.';

  @override
  String get restore => 'Restaurer';

  @override
  String get noGoalsYet =>
      'Aucun objectif. Un objectif comme « Lire 20 chapitres d\'ici mars » se remplit au fil de votre habitude.';

  @override
  String get newGoal => 'Nouvel objectif';

  @override
  String get start => 'Démarrer';

  @override
  String get stop => 'Arrêter';

  @override
  String get navToday => 'Aujourd\'hui';

  @override
  String get navInsights => 'Analyses';

  @override
  String get navStudy => 'Étudier';

  @override
  String get navGoals => 'Objectifs';

  @override
  String get navProfile => 'Profil';

  @override
  String get greetMorning => 'Bonjour';

  @override
  String get greetAfternoon => 'Bon après-midi';

  @override
  String get greetEvening => 'Bonsoir';

  @override
  String get allDoneToday => 'Tout est fait aujourd\'hui. Bravo !';

  @override
  String get quote0 => 'Petits pas, chaque jour.';

  @override
  String get quote1 => 'La régularité bat l\'intensité.';

  @override
  String get quote2 => 'Soyez présent. Le reste suit.';

  @override
  String get quote3 => 'Ne brisez pas la chaîne.';

  @override
  String get quote4 => 'Une habitude à la fois.';

  @override
  String get quote5 => 'Le progrès, pas la perfection.';

  @override
  String get quote6 => 'Vous êtes ce que vous répétez.';

  @override
  String bestStreakPill(int n) {
    return '$n de série max';
  }

  @override
  String levelPill(int n) {
    return 'Niveau $n';
  }

  @override
  String xpToNext(int done, int total, int next) {
    return '$done/$total XP pour le niveau $next';
  }

  @override
  String get moodQuestion => 'Comment vous sentez-vous aujourd\'hui ?';

  @override
  String get mood1 => 'Très mal';

  @override
  String get mood2 => 'Bas';

  @override
  String get mood3 => 'Moyen';

  @override
  String get mood4 => 'Bien';

  @override
  String get mood5 => 'Super';

  @override
  String get moodLast14 => 'Humeur (14 derniers jours)';

  @override
  String get studyBySubject => 'Temps d\'étude par matière';

  @override
  String afterHabit(String name) {
    return 'après $name';
  }

  @override
  String minutesShort(int n) {
    return '$n min';
  }
}
