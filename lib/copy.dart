import 'data/reminders.dart';

/// Malagasy UI copy that the Figma file does not define yet (tooltips,
/// errors, empty states). These are drafts pending review by a native
/// speaker; copy that exists in Figma stays inline next to its widget.
abstract final class Copy {
  static const settings = 'Fikirana';
  static const back = 'Hiverina';
  static const searchPrayers = 'Hikaroka vavaka';
  static const searchPrompt = 'Soraty ny teny tadiavina.';
  static const noResults = 'Tsy nisy vavaka hita.';
  static const favoritesEmpty = 'Tsindrio ny kintana mba hitahiry vavaka eto.';
  static const bookmark = 'Tahirizo';
  static const removeBookmark = 'Esory amin’ny tiana';
  static const bookmarkFailed = 'Tsy voatahiry ny fanovana.';
  static const moreOptions = 'Safidy hafa';
  static const shareFailed = 'Tsy nety ny fizarana ny vavaka.';
  static const decreaseTextSize = 'Hampihena ny haben’ny soratra';
  static const increaseTextSize = 'Hampitombo ny haben’ny soratra';
  static const prayerNotFound = 'Tsy hita ny vavaka.';
  static const loadFailed = 'Nisy olana tamin’ny fakana ny vavaka.';
  static const retry = 'Andramo indray';

  // Reminders (Tsiahy). The list layout is in the Figma "07b · Reminders
  // list" frames; the wording there is a draft too.
  static const remindersLabel = 'Fampahatsiahivana';
  static const daily = "Isan'andro";
  static const reminderDays = 'Andro';
  // Monday first, as DateTime.weekday counts.
  static const weekdays = [
    'Alatsinainy',
    'Talata',
    'Alarobia',
    'Alakamisy',
    'Zoma',
    'Asabotsy',
    'Alahady',
  ];
  static const addReminder = 'Hanampy fampahatsiahivana';
  static const editReminder = 'Ovay ny fampahatsiahivana';
  static const reminderLabel = 'Lohateny';
  static const reminderTime = 'Ora';
  static const saveReminder = 'Tehirizo';
  static const cancelReminderEdit = 'Hanafoana';
  static const reminderTimeInUse =
      'Efa misy fampahatsiahivana amin’io ora sy andro io.';
  static const tooManyReminders =
      'Tsy afaka mihoatra ny ${Reminders.maxNotifications} isan-kerinandro ny '
      'fampahatsiahivana: isaina avy ny andro voafidy. '
      'Esory ny sasany na ahenao ny andro.';
  static const reminderSaveFailed = 'Tsy voatahiry ny fampahatsiahivana.';
  static const deleteReminder = 'Fafao';
  static const permissionDenied =
      'Tsy nahazo alalana handefa fampahatsiahivana.';
  static const remindersChannel = 'Fampahatsiahivana';
  static const reminderTitle = 'Fotoana hivavahana';
  static const reminderBody = 'Andao hivavaka.';
  static const openReminder = 'Sokafy';
  static const hours = 'ora';
  static const minutes = 'minitra';
  static const choosePrayer = 'Hifidy vavaka';
  static const removePrayer = 'Esory ny vavaka';
  static const morningPrayer = 'Vavaka ny maraina';
  static const eveningPrayer = 'Vavaka ny hariva';
}
