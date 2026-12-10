/// Free vs Pro rules in one place. Pure Dart.
///
/// [enforceLimits] is false until in-app billing exists: with it off, nobody
/// is ever blocked, so the app can't lock users out of features they can't buy.
library;

const enforceLimits = false;

const freeHabitLimit = 5;

enum ProFeature { unlimitedHabits, cloudSync, insights, accentThemes, reportCard }

const proBenefits = <ProFeature, String>{
  ProFeature.unlimitedHabits: 'Unlimited habits (free: $freeHabitLimit)',
  ProFeature.cloudSync: 'Sync across all your devices',
  ProFeature.insights: 'Smart insights about your routine',
  ProFeature.accentThemes: 'All accent colours',
  ProFeature.reportCard: 'Shareable weekly report card',
};

/// Whether [feature] may be used. Always true while [enforce] is false.
bool proAllows(ProFeature feature, {required bool isPro, bool enforce = enforceLimits}) {
  if (!enforce || isPro) return true;
  return false;
}

/// May the user create another habit?
bool canAddHabit({
  required int currentCount,
  required bool isPro,
  bool enforce = enforceLimits,
}) =>
    !enforce || isPro || currentCount < freeHabitLimit;
