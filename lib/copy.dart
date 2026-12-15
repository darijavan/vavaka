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
  static const clearHighlight = 'Esory ny fanasongadinana';
  static const favoritesEmpty = 'Tsindrio ny kintana mba hitahiry vavaka eto.';
  static const bookmark = 'Tahirizo';
  static const removeBookmark = 'Esory amin’ny tiana';
  static const bookmarkFailed = 'Tsy voatahiry ny fanovana.';
  static const moreOptions = 'Safidy hafa';
  static const shareFailed = 'Tsy nety ny fizarana ny vavaka.';
  static const textOptions = 'Endriky ny soratra';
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

  // Privacy policy, shortened from PRIVACY.md.
  static const privacyPolicy = 'Politika momba ny fiainana manokana';
  static const privacyIntro =
      'Ity politika ity dia momba ny Vavaka apetraka amin’ny fitaovanao. '
      'Tsy manangona, tsy mandray, tsy mivarotra ary tsy mizara angona momba '
      'anao ny mpamorona azy (Ridjvan). Tsy misy kaonty, tsy misy '
      'dokam-barotra ary tsy misy fanaraha-maso ny fampiasana.';
  static const privacySections = [
    (
      'Ny angona voatahiry',
      'Voatahiry ao amin’ny fitaovanao ny vavaka tianao, ny vavaka novakinao '
          'farany, ny fampahatsiahivana ary ny fikirana.',
    ),
    (
      'Rehefa mivoaka ny fitaovanao ny angona',
      'Raha mandeha ny fanaovana dika tahiry (backup) amin’ny fitaovanao, dia '
          'mety hadika any amin’ny kaontinao manokana, toy ny Google na '
          'iCloud, ny angon’ny Vavaka. Tsy afaka mijery izany ny mpamorona.\n\n'
          'Rehefa mizara vavaka ianao, dia alefa any amin’ny app nofidinao ny '
          'lahatsorany. Ny politikan’io app io no mihatra avy eo.\n\n'
          'Raha mampiasa Vavaka amin’ny Apple Watch ianao, dia mifampita '
          'mivantana amin’ny iPhone izy: ny vavaka tianao, ny novakinao farany '
          'ary ny fampahatsiahivana.',
    ),
    (
      'Fampahatsiahivana',
      'Ny fitaovanao ihany no mandefa ny fampahatsiahivana. Azonao vonoina '
          'ao amin’ny Vavaka na ao amin’ny fikiran’ny fitaovanao izany.',
    ),
    (
      'Famafana ny angona',
      'Azonao esorina ao amin’ny Vavaka ny vavaka tiana sy ny '
          'fampahatsiahivana. Raha te hamafa ny angona rehetra amin’ny '
          'finday na takelaka ianao, dia esory ny Vavaka. Amin’ny Android, '
          'azonao fafana ao amin’ny fikiran’ny fitaovana koa ny angony. Raha '
          'misy dika tahiry, dia fafao ao amin’ny kaontinao izany.',
    ),
    (
      'Fanontaniana',
      'Raha misy fanontaniana, dia manorata any amin’ny mailaka hita ao '
          'amin’ny pejin’ny Vavaka ao amin’ny Google Play, na ao amin’ity '
          'pejy ity (hitan’ny rehetra ny hafatra ao, ka aza asiana ny '
          'mombamomba anao):\n'
          'https://github.com/darijavan/vavaka/issues\n\n'
          'Ny politika feno, amin’ny teny anglisy sy frantsay:\n'
          'https://github.com/darijavan/vavaka/blob/main/PRIVACY.md\n\n'
          'Fanavaozana farany: 15 Desambra 2026',
    ),
  ];
}
