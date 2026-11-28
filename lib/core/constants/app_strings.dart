import 'package:flutter/foundation.dart';

import '../../models/enums.dart';
import '../../services/auth_service.dart' show AuthFailure;
import '../utils/parse_result.dart';
import 'app_strings_tl.dart';


/// The app's languages (Settings > Language).
enum AppLanguage {
  english('en'),
  taglish('tl');

  const AppLanguage(this.code);
  final String code;

  static AppLanguage fromCode(String? code) =>
      code == 'tl' ? AppLanguage.taglish : AppLanguage.english;
}

/// Every visible string lives here. English is written below; Taglish
/// comes from [taglishTexts] and [TaglishStrings] (app_strings_tl.dart),
/// falling back to English for anything not translated.
abstract final class AppStrings {
  /// Current language. The app rebuilds when it changes.
  static final ValueNotifier<AppLanguage> language = ValueNotifier(
    AppLanguage.english,
  );

  static bool get _tl => language.value == AppLanguage.taglish;

  static String _t(String key, String english) =>
      _tl ? (taglishTexts[key] ?? english) : english;

  // Navigation
  static String get navHome =>
      _t('navHome', 'Home');
  static String get navProducts =>
      _t('navProducts', 'Products');
  static String get navSales =>
      _t('navSales', 'Sales');
  static String get navReports =>
      _t('navReports', 'Reports');
  static String get navSettings =>
      _t('navSettings', 'Settings');

  // Common actions
  static String get cancel =>
      _t('cancel', 'Cancel');
  static String get tryAgain =>
      _t('tryAgain', 'Try again');
  static String get seeAll =>
      _t('seeAll', 'See all');
  static String get showDetails =>
      _t('showDetails', 'Show details');
  static String get hideDetails =>
      _t('hideDetails', 'Hide details');
  static String get saving =>
      _t('saving', 'Saving');
  static String get increase =>
      _t('increase', 'Increase');
  static String get decrease =>
      _t('decrease', 'Decrease');

  // Stock status
  static String get stockAvailable =>
      _t('stockAvailable', 'Available');
  static String get stockLow =>
      _t('stockLow', 'Low stock');
  static String get stockOut =>
      _t('stockOut', 'Out of stock');

  static String stockStateLabel(StockState state) => switch (state) {
        StockState.available => stockAvailable,
        StockState.low => stockLow,
        StockState.out => stockOut,
      };

  // Errors
  static String get genericErrorTitle =>
      _t('genericErrorTitle', 'Something went wrong');
  static String get genericErrorMessage =>
      _t('genericErrorMessage', 'Your data is safe on this phone. Please try again.');

  /// Message for a rejected money input.
  static String moneyError(InputError error) =>
      _tl
          ? TaglishStrings.moneyError(error)
          : switch (error) {
        InputError.empty => 'Enter an amount.',
        InputError.invalid => 'Enter numbers only, like 12.50.',
        InputError.tooManyDecimals => 'Use at most 2 decimal places.',
        InputError.wholeNumberOnly => 'Enter numbers only, like 12.50.',
        InputError.notPositive => 'Enter an amount more than 0.',
        InputError.tooLarge => 'That amount is too large.',
      };

  /// Message for a rejected quantity input.
  static String quantityError(InputError error, ProductUnit unit) =>
      _tl
          ? TaglishStrings.quantityError(error, unit)
          : switch (error) {
        InputError.empty => 'Enter a quantity.',
        InputError.invalid => unit.allowsDecimal
            ? 'Enter numbers only, like 1.25.'
            : 'Enter numbers only, like 24.',
        InputError.tooManyDecimals => 'Use at most 3 decimal places.',
        InputError.wholeNumberOnly =>
          'Use whole numbers for ${unit.plural}.',
        InputError.notPositive => 'Enter a quantity more than 0.',
        InputError.tooLarge => 'That quantity is too large.',
      };

  // Sync chip
  static String get syncBackedUpPrefix =>
      _t('syncBackedUpPrefix', 'Backed up');
  static String get syncSyncing =>
      _t('syncSyncing', 'Backing up...');
  static String get syncProblem =>
      _t('syncProblem', 'Sync problem');
  static String syncOffline(int pending) =>
      _tl
          ? TaglishStrings.syncOffline(pending)
          : pending == 0 ? 'Offline' : 'Offline: $pending to back up';

  // Phase placeholders (replaced as each phase lands)
  static String get comingSoonTitle =>
      _t('comingSoonTitle', 'Coming soon');
  static String get homeComing =>
      _t('homeComing', 'Your sales and stock summary will appear here (Phase 5).');
  static String get productsComing =>
      _t('productsComing', 'Add and manage your products here (Phase 5).');
  static String get settingsComing =>
      _t('settingsComing', 'Backup and more settings arrive in later phases.');

  // Welcome
  static String get welcomeTagline =>
      _t('welcomeTagline', 'Track your stock and sales, even without signal.');
  static String get getStarted =>
      _t('getStarted', 'Get started');
  static String get haveAccount =>
      _t('haveAccount', 'I already have an account');

  // Sign in / create account
  static String get createAccountTitle =>
      _t('createAccountTitle', 'Create your account');
  static String get signInTitle =>
      _t('signInTitle', 'Sign in');
  static String get createAccountIntro =>
      _t('createAccountIntro', 'Your account keeps a backup of your store in the cloud.');
  static String get signInIntro =>
      _t('signInIntro', 'Welcome back. Sign in to your store.');
  static String get emailLabel =>
      _t('emailLabel', 'Email');
  static String get passwordLabel =>
      _t('passwordLabel', 'Password');
  static String get confirmPasswordLabel =>
      _t('confirmPasswordLabel', 'Confirm password');
  static String get passwordHelper =>
      _t('passwordHelper', 'At least 8 characters, with a symbol like @ # !');
  static String get createAccountButton =>
      _t('createAccountButton', 'Create account');
  static String get signInButton =>
      _t('signInButton', 'Sign in');
  static String get switchToSignIn =>
      _t('switchToSignIn', 'Already have an account? Sign in');
  static String get switchToCreate =>
      _t('switchToCreate', 'New here? Create an account');
  static String get showPassword =>
      _t('showPassword', 'Show password');
  static String get hidePassword =>
      _t('hidePassword', 'Hide password');
  static String get oneTimeInternet =>
      _t('oneTimeInternet', 'You need internet once to set up your account. After that, the app '
      'works offline.');

  static String get emailInvalid =>
      _t('emailInvalid', 'Enter a valid email address.');
  static String get passwordTooShort =>
      _t('passwordTooShort', 'Use at least 8 characters.');
  static String get passwordsDontMatch =>
      _t('passwordsDontMatch', "Passwords don't match.");
  static String get passwordRequired =>
      _t('passwordRequired', 'Enter your password.');

  static String confirmEmailSent(String email) =>
      _tl
          ? TaglishStrings.confirmEmailSent(email)
          : 'We sent a confirmation link to $email. Open it, then come back and '
      'sign in.';

  static String authFailureMessage(AuthFailure kind) =>
      _tl
          ? TaglishStrings.authFailureMessage(kind)
          : switch (kind) {
        AuthFailure.noInternet =>
          'No internet connection. Connect to Wi-Fi or mobile data and try '
              'again. After setup, the app works offline.',
        AuthFailure.invalidCredentials => 'Wrong email or password.',
        AuthFailure.emailInUse =>
          'This email already has an account. Sign in instead.',
        AuthFailure.weakPassword =>
          'Choose a stronger password: at least 8 characters with letters '
              'and numbers.',
        AuthFailure.invalidEmail => emailInvalid,
        AuthFailure.emailNotConfirmed =>
          'Confirm your email first. Check your inbox for the link.',
        AuthFailure.rateLimited =>
          'Too many tries. Wait a minute, then try again.',
        AuthFailure.signupDisabled =>
          'New accounts are turned off in this cloud project.',
        AuthFailure.badCode =>
          'That code is wrong or too old. Send a new code.',
        AuthFailure.samePassword =>
          'That is your current password. Choose a different one.',
        AuthFailure.unknown => 'Something went wrong. Please try again.',
      };

  // PIN
  static String get pinOfferTitle =>
      _t('pinOfferTitle', 'Lock the app with a PIN?');
  static String get pinOfferMessage =>
      _t('pinOfferMessage', 'A PIN stops others from opening your store records on this phone. '
      'You can change this anytime in Settings.');
  static String get setPin =>
      _t('setPin', 'Set a PIN');
  static String get skipForNow =>
      _t('skipForNow', 'Skip for now');
  static String get enterNewPin =>
      _t('enterNewPin', 'Choose a PIN');
  static String get confirmNewPin =>
      _t('confirmNewPin', 'Enter the same PIN again');
  static String get pinsDontMatch =>
      _t('pinsDontMatch', "PINs don't match. Try again.");
  static String get pinDigits4 =>
      _t('pinDigits4', '4 digits');
  static String get pinDigits6 =>
      _t('pinDigits6', '6 digits');
  static String get pinSaved =>
      _t('pinSaved', 'PIN set');
  static String get pinRemoved =>
      _t('pinRemoved', 'PIN removed');
  static String get enterPin =>
      _t('enterPin', 'Enter your PIN');
  static String get forgotPin =>
      _t('forgotPin', 'Forgot PIN?');
  static String get forgotPinTitle =>
      _t('forgotPinTitle', 'Remove the PIN');
  static String get forgotPinMessage =>
      _t('forgotPinMessage', 'Enter your account password to remove the PIN. This needs internet.');
  static String get removePinButton =>
      _t('removePinButton', 'Remove PIN');
  static String get pinRemovedAfterReset =>
      _t('pinRemovedAfterReset', 'PIN removed. You can set a new one in Settings.');
  static String wrongPin(int triesLeft) =>
      _tl
          ? TaglishStrings.wrongPin(triesLeft)
          : triesLeft == 1
      ? 'Wrong PIN. 1 try left before a short wait.'
      : 'Wrong PIN. $triesLeft tries left before a short wait.';
  static String pinWait(int seconds) =>
      _tl
          ? TaglishStrings.pinWait(seconds)
          : 'Too many wrong tries. Try again in $seconds seconds.';

  // Settings: account and security
  static String get languageTitle =>
      _t('languageTitle', 'Language');
  static String get languageEnglish =>
      _t('languageEnglish', 'English');
  static String get languageTaglish =>
      _t('languageTaglish', 'Taglish');
  static String get settingsSecurity =>
      _t('settingsSecurity', 'Security');
  static String get settingsAccount =>
      _t('settingsAccount', 'Account');
  static String get settingsDeveloper =>
      _t('settingsDeveloper', 'Developer');
  static String get changePin =>
      _t('changePin', 'Change PIN');
  static String get pinOnSubtitle =>
      _t('pinOnSubtitle', 'The app asks for your PIN when opened.');
  static String get pinOffSubtitle =>
      _t('pinOffSubtitle', 'Anyone with this phone can open the app.');
  static String get removePinConfirmTitle =>
      _t('removePinConfirmTitle', 'Remove the PIN?');
  static String get removePinConfirmMessage =>
      _t('removePinConfirmMessage', 'Anyone with this phone will be able to open TindahanTrack.');
  static String get signOut =>
      _t('signOut', 'Sign out');
  static String get signOutConfirmTitle =>
      _t('signOutConfirmTitle', 'Sign out?');
  static String get signOutConfirmMessage =>
      _t('signOutConfirmMessage', "You'll need internet to sign in again. The PIN on this phone will be "
      'removed.');
  // Account status only. Whether the phone is online is shown by the sync
  // status (Phase 9), not here.
  static String get cloudConnected =>
      _t('cloudConnected', 'Signed in for cloud backup');
  static String get cloudWaiting =>
      _t('cloudWaiting', 'Cloud backup resumes the next time you are online');

  // Store setup (S03)
  static String get storeSetupTitle =>
      _t('storeSetupTitle', 'Your store');
  static String get storeSetupHeading =>
      _t('storeSetupHeading', "What's your store called?");
  static String get storeNameLabel =>
      _t('storeNameLabel', 'Store name');
  static String get storeNameHelper =>
      _t('storeNameHelper', 'Shown on your dashboard and reports. You can change it later.');
  static String get storeNameHint =>
      _t('storeNameHint', 'e.g. Tindahan ni Aling Nena');
  static String get storeNameRequired =>
      _t('storeNameRequired', 'Enter your store name.');
  static String get storeNameTooLong =>
      _t('storeNameTooLong', 'Use 60 characters or fewer.');
  static String get storeNameNeedsLetters =>
      _t('storeNameNeedsLetters', 'Use a name with letters, like Tindahan ni Aling Nena.');

  /// Validation message for a store name, or null when it is fine.
  static String? storeNameError(String input) {
    final text = input.trim();
    if (text.isEmpty) return storeNameRequired;
    if (text.length > 60) return storeNameTooLong;
    if (!RegExp(r'\p{L}', unicode: true).hasMatch(text)) {
      return storeNameNeedsLetters;
    }
    return null;
  }
  static String get continueButton =>
      _t('continueButton', 'Continue');
  static String get storeSaveFailed =>
      _t('storeSaveFailed', 'Could not save the store name. Please try again.');

  // Session (opening the phone database)
  static String get sessionOpenFailedTitle =>
      _t('sessionOpenFailedTitle', "Couldn't open your store data");
  static String get sessionOpenFailedMessage =>
      _t('sessionOpenFailedMessage', 'Nothing was deleted. Close the app and open it again, or try now.');

  // Settings: store
  static String get settingsStore =>
      _t('settingsStore', 'Store');
  static String get editStoreName =>
      _t('editStoreName', 'Change store name');
  static String get save =>
      _t('save', 'Save');
  static String get storeNameSaved =>
      _t('storeNameSaved', 'Store name saved');

  // Products: list
  static String get searchProducts =>
      _t('searchProducts', 'Search products');
  static String get clearSearch =>
      _t('clearSearch', 'Clear search');
  static String get filterAll =>
      _t('filterAll', 'All');
  static String get filterLow =>
      _t('filterLow', 'Low stock');
  static String get filterOut =>
      _t('filterOut', 'Out of stock');
  static String get filterAvailable =>
      _t('filterAvailable', 'Available');
  static String get allCategories =>
      _t('allCategories', 'All categories');
  static String get uncategorized =>
      _t('uncategorized', 'Uncategorized');
  static String get addProduct =>
      _t('addProduct', 'Add product');
  static String get categoriesTitle =>
      _t('categoriesTitle', 'Categories');
  static String get archivedProductsTitle =>
      _t('archivedProductsTitle', 'Trash');
  static String get noProductsTitle =>
      _t('noProductsTitle', 'No products yet');
  static String get noProductsMessage =>
      _t('noProductsMessage', 'Add your first product to start tracking stock.');
  static String noMatchesTitle(String search) =>
      _tl
          ? TaglishStrings.noMatchesTitle(search)
          : search.trim().isEmpty
      ? 'No products match these filters'
      : 'No products match "${search.trim()}"';
  static String get noMatchesMessage =>
      _t('noMatchesMessage', 'Try a different search, or clear the filters.');
  static String get clearFilters =>
      _t('clearFilters', 'Clear filters');
  static String get noArchivedTitle =>
      _t('noArchivedTitle', 'Trash is empty');
  static String get noArchivedMessage =>
      _t('noArchivedMessage', 'Products you delete go here. You can restore them, or delete them '
      'forever.');
  static String get loadProductsFailed =>
      _t('loadProductsFailed', "Products couldn't be loaded.");
  static String perUnit(String unit) =>
      _tl
          ? TaglishStrings.perUnit(unit)
          : 'per $unit';
  static String priceFor(String unit) =>
      _tl
          ? TaglishStrings.priceFor(unit)
          : 'Price per $unit';

  // Products: detail
  static String get productDetails =>
      _t('productDetails', 'Product details');
  static String get editProduct =>
      _t('editProduct', 'Edit product');
  static String get archiveProduct =>
      _t('archiveProduct', 'Delete');
  static String get deleteProductTitle =>
      _t('deleteProductTitle', 'Delete this product?');
  static String get restoreProduct =>
      _t('restoreProduct', 'Restore');
  static String get sellingPriceLabel =>
      _t('sellingPriceLabel', 'Selling price');
  static String get purchaseCostLabel =>
      _t('purchaseCostLabel', 'Purchase cost');
  static String get profitPerUnit =>
      _t('profitPerUnit', 'Profit per unit');
  static String get costNotSet =>
      _t('costNotSet', 'Cost not set');
  static String get unitLabel =>
      _t('unitLabel', 'Unit');
  static String get categoryLabel =>
      _t('categoryLabel', 'Category');
  static String get lastUpdated =>
      _t('lastUpdated', 'Last updated');
  static String get stockHistory =>
      _t('stockHistory', 'Stock history');
  static String get noStockHistory =>
      _t('noStockHistory', 'No stock changes yet. Restocks and sales will be listed here.');
  static String get showMore =>
      _t('showMore', 'Show more');
  static String alertWhen(String qty) =>
      _tl
          ? TaglishStrings.alertWhen(qty)
          : 'Alert when $qty or less';
  static String get noAlertLevel =>
      _t('noAlertLevel', 'No low-stock alert set');
  static String archiveConfirmMessage(String name, String? stockLeft) =>
      _tl
          ? TaglishStrings.archiveConfirmMessage(name, stockLeft)
          : 'Move $name to the Trash? It will be hidden from your lists and alerts. '
      'Past sales stay in your reports. You can restore it from '
      'Products > Trash.'
      '${stockLeft == null ? '' : ' It still has $stockLeft in stock.'}';
  static String get productArchived =>
      _t('productArchived', 'Moved to Trash');
  static String get productRestored =>
      _t('productRestored', 'Product restored');
  static String get productNotFound =>
      _t('productNotFound', 'This product no longer exists.');
  static String get archivedBanner =>
      _t('archivedBanner', 'This product is in the Trash. It is hidden from lists and alerts.');
  static String get deleteForever =>
      _t('deleteForever', 'Delete forever');
  static String get deleteForeverTitle =>
      _t('deleteForeverTitle', 'Delete forever?');
  static String deleteForeverMessage(String name) =>
      _tl
          ? TaglishStrings.deleteForeverMessage(name)
          : "Delete $name forever? You can't restore it. Past sales still show it "
      'in your reports and sales history.';
  static String get productDeletedForever =>
      _t('productDeletedForever', 'Deleted forever');
  static String get deletedForeverBanner =>
      _t('deletedForeverBanner', 'This product was deleted forever. Its past sales stay in your reports.');
  static String get emptyTrash =>
      _t('emptyTrash', 'Empty Trash');
  static String get emptyTrashTitle =>
      _t('emptyTrashTitle', 'Empty the Trash?');
  static String emptyTrashMessage(int n) =>
      _tl
          ? TaglishStrings.emptyTrashMessage(n)
          : 'Delete ${n == 1 ? 'the 1 product' : 'all $n products'} in the Trash '
      "forever? You can't restore them. Past sales stay in your reports.";
  static String get trashEmptied =>
      _t('trashEmptied', 'Trash emptied');
  static String get trashSubtitle =>
      _t('trashSubtitle', 'Deleted products you can restore');

  static String movementLabel(MovementType type) =>
      _tl
          ? TaglishStrings.movementLabel(type)
          : switch (type) {
        MovementType.sale => 'Sale',
        MovementType.restock => 'Restock',
        MovementType.adjustment => 'Adjustment',
        MovementType.saleReversal => 'Reversal',
      };

  // Products: form
  static String get addProductTitle =>
      _t('addProductTitle', 'Add product');
  static String get productNameLabel =>
      _t('productNameLabel', 'Product name');
  static String get productNameHint =>
      _t('productNameHint', 'e.g. Coke Mismo 290ml');
  static String get productNameRequired =>
      _t('productNameRequired', 'Enter the product name.');
  static String get productNameTooLong =>
      _t('productNameTooLong', 'Use 80 characters or fewer.');
  static String get productNameInUse =>
      _t('productNameInUse', 'Another product already has this name.');
  static String get unitRequired =>
      _t('unitRequired', 'Choose a unit.');
  static String get sellingPriceRequiredLabel =>
      _t('sellingPriceRequiredLabel', 'Selling price');
  static String get purchaseCostHelper =>
      _t('purchaseCostHelper', 'What you pay the supplier per unit. Used to estimate profit.');
  static String get startingStockLabel =>
      _t('startingStockLabel', 'Starting stock');
  static String get startingStockHelper =>
      _t('startingStockHelper', 'How many you have now. Leave empty for 0.');
  static String get alertAtLabel =>
      _t('alertAtLabel', 'Alert me at');
  static String get alertAtHelper =>
      _t('alertAtHelper', "You'll be notified when stock is this low or lower.");
  static String get noCategory =>
      _t('noCategory', 'No category');
  static String get newCategoryOption =>
      _t('newCategoryOption', 'New category');
  static String get photoLabel =>
      _t('photoLabel', 'Photo (optional)');
  // Utang / listahan
  static String get utangTitle =>
      _t('utangTitle', 'Utang');
  static String get utangSettingsSubtitle =>
      _t('utangSettingsSubtitle', 'Customers who buy on credit (listahan)');
  static String utangHomeTitle(String total) =>
      _tl
          ? TaglishStrings.utangHomeTitle(total)
          : 'Utang: $total';
  static String get utangHomeEmpty =>
      _t('utangHomeEmpty', 'Track customers who buy on credit (listahan)');
  static String utangSummaryLine(int owing, String collected) =>
      _tl
          ? TaglishStrings.utangSummaryLine(owing, collected)
          : '$owing ${owing == 1 ? 'customer owes' : 'customers owe'} · '
      'collected today $collected';
  static String get utangTotalLabel =>
      _t('utangTotalLabel', 'Total utang');
  static String get utangBalanceLabel =>
      _t('utangBalanceLabel', 'Owes now');
  static String utangLimitLine(String limit) =>
      _tl
          ? TaglishStrings.utangLimitLine(limit)
          : 'Limit $limit';
  static String get utangOverLimitShort =>
      _t('utangOverLimitShort', 'Over limit');
  static String utangOverLimit(String limit) =>
      _tl
          ? TaglishStrings.utangOverLimit(limit)
          : 'This goes over their limit of $limit. You can still record it.';
  static String get utangPaidUp =>
      _t('utangPaidUp', 'Paid up');
  static String get utangHistory =>
      _t('utangHistory', 'History');
  static String get utangNoHistory =>
      _t('utangNoHistory', 'Nothing yet.');
  static String utangSaleLine(String no) =>
      _tl
          ? TaglishStrings.utangSaleLine(no)
          : 'Bought on utang ($no)';
  static String get utangPaymentLine =>
      _t('utangPaymentLine', 'Payment');
  static String get voidedTag =>
      _t('voidedTag', 'Voided');
  static String get paidWith =>
      _t('paidWith', 'Paid with');
  static String get paidCash =>
      _t('paidCash', 'Cash');
  static String get paidUtang =>
      _t('paidUtang', 'Utang');
  static String get utangForWho =>
      _t('utangForWho', 'Who is buying?');
  static String get utangChooseCustomer =>
      _t('utangChooseCustomer', 'Choose the customer');
  static String utangBalanceAfter(String now, String after) =>
      _tl
          ? TaglishStrings.utangBalanceAfter(now, after)
          : 'Owes $now → $after after this sale';
  static String utangConfirmMessage(String name, String total, String after) =>
      _tl
          ? TaglishStrings.utangConfirmMessage(name, total, after)
          : '$total on utang for $name. They will owe $after.';
  static String utangReceiptLine(String name) =>
      _tl
          ? TaglishStrings.utangReceiptLine(name)
          : 'Utang: $name';
  static String get choose =>
      _t('choose', 'Choose');
  static String get change =>
      _t('change', 'Change');
  static String get addCustomer =>
      _t('addCustomer', 'Add customer');
  static String get editCustomer =>
      _t('editCustomer', 'Edit customer');
  static String get saveCustomer =>
      _t('saveCustomer', 'Save customer');
  static String get removeCustomer =>
      _t('removeCustomer', 'Remove customer');
  static String get removeCustomerTitle =>
      _t('removeCustomerTitle', 'Remove this customer?');
  static String removeCustomerMessage(String name) =>
      _tl
          ? TaglishStrings.removeCustomerMessage(name)
          : '$name will be hidden. Their past sales and payments stay in your '
      'records.';
  static String get customerStillOwes =>
      _t('customerStillOwes', 'This customer still owes. Record their payment first.');
  static String get customerNotFound =>
      _t('customerNotFound', 'Customer not found');
  static String get customerName =>
      _t('customerName', 'Name');
  static String get customerPhone =>
      _t('customerPhone', 'Phone (optional)');
  static String get creditLimit =>
      _t('creditLimit', 'Credit limit (optional)');
  static String get creditLimitHelper =>
      _t('creditLimitHelper', 'The app warns you when their utang goes above this.');
  static String get noteOptional =>
      _t('noteOptional', 'Note (optional)');
  static String get customerSearchHint =>
      _t('customerSearchHint', 'Search or type a new name');
  static String addCustomerNamed(String name) =>
      _tl
          ? TaglishStrings.addCustomerNamed(name)
          : 'Add "$name" as a customer';
  static String get customerNameFirst =>
      _t('customerNameFirst', 'Type the customer\'s name first.');
  static String get customerNameTaken =>
      _t('customerNameTaken', 'A customer with this name already exists.');
  static String get customerNameRequired =>
      _t('customerNameRequired', 'Enter a name (up to 60 letters).');
  static String get customerPhoneTooLong =>
      _t('customerPhoneTooLong', 'Use 20 characters or fewer.');
  static String get noCustomersTitle =>
      _t('noCustomersTitle', 'No customers yet');
  static String get noCustomersYet =>
      _t('noCustomersYet', 'When someone buys on utang, choose "Utang" in Record sale and type '
      'their name.');
  static String get recordPayment =>
      _t('recordPayment', 'Record payment');
  static String get sendReminder =>
      _t('sendReminder', 'Send a reminder');
  static String paymentFrom(String name) =>
      _tl
          ? TaglishStrings.paymentFrom(name)
          : 'Payment from $name';
  static String utangBalanceNow(String balance) =>
      _tl
          ? TaglishStrings.utangBalanceNow(balance)
          : 'Owes $balance now';
  static String get paymentAmount =>
      _t('paymentAmount', 'Amount paid');
  static String payAll(String balance) =>
      _tl
          ? TaglishStrings.payAll(balance)
          : 'Paid in full ($balance)';
  static String paymentTooMuch(String balance) =>
      _tl
          ? TaglishStrings.paymentTooMuch(balance)
          : 'That is more than they owe ($balance).';
  static String get paymentSaved =>
      _t('paymentSaved', 'Payment recorded.');
  static String get paymentVoided =>
      _t('paymentVoided', 'Payment voided.');
  static String get voidPayment =>
      _t('voidPayment', 'Void payment');
  static String get voidPaymentTitle =>
      _t('voidPaymentTitle', 'Void this payment?');
  static String voidPaymentMessage(String amount) =>
      _tl
          ? TaglishStrings.voidPaymentMessage(amount)
          : 'Only if it was typed by mistake. The $amount goes back on their '
      'utang. It stays in the history, crossed out.';
  static String utangReminder(String name, String store, String balance) =>
      _tl
          ? TaglishStrings.utangReminder(name, store, balance)
          : 'Hi $name! Friendly reminder: your utang'
      '${store.isEmpty ? '' : ' at $store'} is $balance. Salamat po!';
  static String get syncNotSetUp =>
      _t('syncNotSetUp', 'Some new features are not backed up yet: run the latest update in '
      'supabase/migrations in Supabase. Their data is safe on this phone.');

  // Tingi (packs)
  static String get packSwitch =>
      _t('packSwitch', 'Comes in packs (tingi)');
  static String packSwitchHelper(String units) =>
      _tl
          ? TaglishStrings.packSwitchHelper(units)
          : 'Bought by the box or pack, sold by $units';
  static String get packNameLabel =>
      _t('packNameLabel', 'Pack name');
  static String get packNameHint =>
      _t('packNameHint', 'box, pack, ream...');
  static String get packNameHelper =>
      _t('packNameHelper', 'What you call one pack');
  static String get packWord =>
      _t('packWord', 'pack');
  static String packSizeLabel(String pack, String units) =>
      _tl
          ? TaglishStrings.packSizeLabel(pack, units)
          : 'How many $units in one $pack';
  static String get packPriceLabel =>
      _t('packPriceLabel', 'Price of a whole pack');
  static String get packPriceHelper =>
      _t('packPriceHelper', 'Optional, if a whole pack sells for less');
  static String get packNameRequired =>
      _t('packNameRequired', 'Enter the pack name, like "box".');
  static String get packNameTooLong =>
      _t('packNameTooLong', 'Use 20 letters or fewer.');
  static String packSizeTooSmall(String unit) =>
      _tl
          ? TaglishStrings.packSizeTooSmall(unit)
          : 'A pack must have more than 1 $unit.';
  static String packPriceUneven(String size) =>
      _tl
          ? TaglishStrings.packPriceUneven(size)
          : "This price doesn't split evenly into $size. Change it by a few "
      'centavos.';
  static String get packInvalid =>
      _t('packInvalid', 'Check the pack details.');
  static String get packLabel =>
      _t('packLabel', 'Pack');
  static String packSummary(String pack, String size, String? price) =>
      _tl
          ? TaglishStrings.packSummary(pack, size, price)
          : '1 $pack = $size${price == null ? '' : ' · $price'}';
  static String packsToAdd(String pack) =>
      _tl
          ? TaglishStrings.packsToAdd(pack)
          : 'How many ${pack}s to add';
  static String packEquals(String pack, String size) =>
      _tl
          ? TaglishStrings.packEquals(pack, size)
          : '1 $pack = $size';
  static String packsAddPreview(String pieces, String after) =>
      _tl
          ? TaglishStrings.packsAddPreview(pieces, after)
          : 'That is $pieces. New stock will be $after.';
  static String costPerPackThisTime(String pack) =>
      _tl
          ? TaglishStrings.costPerPackThisTime(pack)
          : 'Cost per $pack this time';
  static String packsCount(String pack) =>
      _tl
          ? TaglishStrings.packsCount(pack)
          : 'How many ${pack}s';
  static String packPieces(String pieces) => '= $pieces';
  static String pricePerPack(String pack) =>
      _tl
          ? TaglishStrings.pricePerPack(pack)
          : 'Price per $pack';

  // Restock list
  static String get restockTitle =>
      _t('restockTitle', 'Restock list');
  static String get restockSubtitle =>
      _t('restockSubtitle', 'What to buy: low and out of stock');
  static String restockHint(int n, int days) =>
      _tl
          ? TaglishStrings.restockHint(n, days)
          : '$n ${n == 1 ? 'product is' : 'products are'} low or out. '
      '"Buy" suggests enough for about a week, from sales in the last '
      '$days days. Change it as you like, then share the list.';
  static String get restockOut =>
      _t('restockOut', 'Out of stock');
  static String restockLeft(String qty) =>
      _tl
          ? TaglishStrings.restockLeft(qty)
          : '$qty left';
  static String restockSold(String qty, int days) =>
      _tl
          ? TaglishStrings.restockSold(qty, days)
          : 'Sold $qty in $days days';
  static String get restockBuy =>
      _t('restockBuy', 'Buy');
  static String get restockShare =>
      _t('restockShare', 'Share list');
  static String restockShareTitle(String store, String date) =>
      _tl
          ? TaglishStrings.restockShareTitle(store, date)
          : 'Restock list${store.isEmpty ? '' : ' - $store'} ($date)';
  static String get restockEmptyTitle =>
      _t('restockEmptyTitle', 'Nothing to restock');
  static String get restockEmptyMessage =>
      _t('restockEmptyMessage', 'No product is low or out of stock right now.');

  // Edit prices
  static String get pricesTitle =>
      _t('pricesTitle', 'Edit prices');
  static String get pricesSubtitle =>
      _t('pricesSubtitle', 'Prices and costs of many products');
  static String get pricesPrice =>
      _t('pricesPrice', 'Price');
  static String get pricesCost =>
      _t('pricesCost', 'Cost');
  static String get pricesSave =>
      _t('pricesSave', 'Save prices');
  static String pricesSaveN(int n) =>
      _tl
          ? TaglishStrings.pricesSaveN(n)
          : 'Save $n ${n == 1 ? 'change' : 'changes'}';
  static String pricesConfirmTitle(int n) =>
      _tl
          ? TaglishStrings.pricesConfirmTitle(n)
          : 'Change prices of $n ${n == 1 ? 'product' : 'products'}?';
  static String get pricesConfirmMessage =>
      _t('pricesConfirmMessage', 'New sales use the new prices. Past sales keep the prices they had.');
  static String pricesSaved(int n) =>
      _tl
          ? TaglishStrings.pricesSaved(n)
          : 'Prices updated for $n ${n == 1 ? 'product' : 'products'}.';
  static String pricesFailed(String? name) =>
      _tl
          ? TaglishStrings.pricesFailed(name)
          : name == null
      ? "Couldn't save the prices. Your data is safe; please try again."
      : 'Check the price of $name.';
  static String get pricesNothingChanged =>
      _t('pricesNothingChanged', 'No price was changed.');
  static String get pricesFixFirst =>
      _t('pricesFixFirst', 'Fix the prices marked in red first.');
  static String get pricesDiscardMessage =>
      _t('pricesDiscardMessage', 'The prices you changed will be lost.');
  static String get pricesRaise =>
      _t('pricesRaise', 'Raise all shown');
  static String pricesRaiseHint(int n) =>
      _tl
          ? TaglishStrings.pricesRaiseHint(n)
          : 'Add to the selling price of the $n '
      '${n == 1 ? 'product' : 'products'} shown. Nothing is saved until '
      'you tap Save.';
  static String get pricesRaiseAmount =>
      _t('pricesRaiseAmount', 'Amount');
  static String get pricesApply =>
      _t('pricesApply', 'Apply');

  // Quick sale
  static String get quickSaleTitle =>
      _t('quickSaleTitle', 'Quick sale');
  static String get quickSaleSubtitle =>
      _t('quickSaleSubtitle', 'Finish a sale from the scanner, without the confirm step');
  static String get finishSale =>
      _t('finishSale', 'Finish sale');

  // Count stock
  static String get countTitle =>
      _t('countTitle', 'Count stock');
  static String get countHint =>
      _t('countHint', 'Type what is on the shelf now. Leave empty to skip a product.');
  static String countNow(String qty) =>
      _tl
          ? TaglishStrings.countNow(qty)
          : 'Now: $qty';
  static String countDiff(String sign, String qty) => '$sign$qty';
  static String get countBadNumber =>
      _t('countBadNumber', 'Check this number');
  static String get countSave =>
      _t('countSave', 'Save counts');
  static String countSaveN(int n) =>
      _tl
          ? TaglishStrings.countSaveN(n)
          : 'Save $n ${n == 1 ? 'change' : 'changes'}';
  static String countConfirmTitle(int n) =>
      _tl
          ? TaglishStrings.countConfirmTitle(n)
          : 'Update stock for $n ${n == 1 ? 'product' : 'products'}?';
  static String get countConfirmMessage =>
      _t('countConfirmMessage', 'Each one is saved in its stock history as "Stock count".');
  static String countSaved(int n) =>
      _tl
          ? TaglishStrings.countSaved(n)
          : 'Stock updated for $n ${n == 1 ? 'product' : 'products'}.';
  static String countFailed(String? name) =>
      _tl
          ? TaglishStrings.countFailed(name)
          : name == null
      ? "Couldn't save the counts. Your data is safe; please try again."
      : 'Check the number for $name.';
  static String get countNothingChanged =>
      _t('countNothingChanged', 'Nothing to save: every count matches the stock.');
  static String get countFixNumbers =>
      _t('countFixNumbers', 'Fix the numbers marked in red first.');
  static String get countDiscardTitle =>
      _t('countDiscardTitle', 'Leave without saving?');
  static String get countDiscardMessage =>
      _t('countDiscardMessage', 'The counts you typed will be lost.');
  static String get noMatchingProducts =>
      _t('noMatchingProducts', 'No products match.');

  // Link barcodes
  static String get linkBarcodesTitle =>
      _t('linkBarcodesTitle', 'Link barcodes');
  static String linkWhichProduct(String code) =>
      _tl
          ? TaglishStrings.linkWhichProduct(code)
          : 'Which product is this? ($code)';
  static String linkAlready(String name) =>
      _tl
          ? TaglishStrings.linkAlready(name)
          : 'Already linked to $name.';
  static String linkDone(String name) =>
      _tl
          ? TaglishStrings.linkDone(name)
          : 'Linked to $name. Scan the next package.';
  static String linkSkipped(String code) =>
      _tl
          ? TaglishStrings.linkSkipped(code)
          : 'Skipped $code.';

  // Import products
  static String get importTitle =>
      _t('importTitle', 'Import products');
  static String get importSettingsSubtitle =>
      _t('importSettingsSubtitle', 'Add many products at once from a list file');
  static String get importHowTitle =>
      _t('importHowTitle', 'Add many products at once');
  static String get importHowBody =>
      _t('importHowBody', 'Make a list in Excel or Google Sheets with these columns, then save '
      'it as a CSV file and choose it here.');
  static String get importExample =>
      _t('importExample', 'name,category,unit,price,cost,stock,alert,barcode\n'
      'Lucky Me Pancit Canton,Noodles,packs,18,15,24,5,\n'
      'Coke Mismo 290ml,Drinks,bottles,20,,12,6,');
  static String get importHowNote =>
      _t('importHowNote', 'Only name, unit and price are needed. Units: pcs, packs, bottles, '
      'boxes, sachets, kg, g. Missing categories are created for you.');
  static String get importChooseFile =>
      _t('importChooseFile', 'Choose list file');
  static String get importOtherFile =>
      _t('importOtherFile', 'Choose a different file');
  static String get importAnotherFile =>
      _t('importAnotherFile', 'Import another file');
  static String get importReadFailed =>
      _t('importReadFailed', "Couldn't read that file.");
  static String importFound(int products, int categories) =>
      _tl
          ? TaglishStrings.importFound(products, categories)
          : '$products ${products == 1 ? 'product' : 'products'} in '
      '$categories ${categories == 1 ? 'category' : 'categories'}';
  static String get importExistingNote =>
      _t('importExistingNote', 'Products already in your store are not added again.');
  static String importButton(int n) =>
      _tl
          ? TaglishStrings.importButton(n)
          : 'Add $n ${n == 1 ? 'product' : 'products'}';
  static String importProgress(int done, int total) =>
      _tl
          ? TaglishStrings.importProgress(done, total)
          : 'Adding $done of $total...';
  static String importAdded(int n) =>
      _tl
          ? TaglishStrings.importAdded(n)
          : '$n ${n == 1 ? 'product' : 'products'} added';
  static String importCategorized(int n) =>
      _tl
          ? TaglishStrings.importCategorized(n)
          : '$n already in your store got their category.';
  static String importSkipped(List<String> names) =>
      _tl
          ? TaglishStrings.importSkipped(names)
          : 'Already in your store, left as is: ${names.take(5).join(', ')}'
      '${names.length > 5 ? ' and ${names.length - 5} more' : ''}.';
  static String get importAfterNote =>
      _t('importAfterNote', 'Check prices and add stock when you count your shelves. Everything is '
      'backed up like any other change.');
  static String importProblems(int n) =>
      _tl
          ? TaglishStrings.importProblems(n)
          : '$n ${n == 1 ? 'line was' : 'lines were'} skipped:';
  static String importMoreProblems(int n) =>
      _tl
          ? TaglishStrings.importMoreProblems(n)
          : '...and $n more';

  static String get ownerPhoto =>
      _t('ownerPhoto', 'Your photo');
  static String get ownerPhotoHint =>
      _t('ownerPhotoHint', 'Add your photo to make the app yours. It stays on this phone.');

  // Selling streak (Home)
  static String streakTitle(int days) =>
      _tl
          ? TaglishStrings.streakTitle(days)
          : days == 0
      ? 'No selling streak yet'
      : days == 1
      ? '1-day selling streak'
      : '$days-day selling streak';
  static String get streakDoneToday =>
      _t('streakDoneToday', "You recorded a sale today. Great job!");
  static String get streakKeepItUp =>
      _t('streakKeepItUp', 'Record a sale today to keep your streak!');
  static String get streakStart =>
      _t('streakStart', 'Record a sale today to start a streak.');
  static String streakBest(int days) =>
      _tl
          ? TaglishStrings.streakBest(days)
          : 'Your best: $days days in a row';

  static String get takePhoto =>
      _t('takePhoto', 'Take photo');
  static String get choosePhoto =>
      _t('choosePhoto', 'Choose photo');
  static String get removePhoto =>
      _t('removePhoto', 'Remove photo');
  static String get photoFailed =>
      _t('photoFailed', "Couldn't add the photo. Try again.");
  static String get saveProduct =>
      _t('saveProduct', 'Save product');
  static String get productSaved =>
      _t('productSaved', 'Product saved');
  static String get discardTitle =>
      _t('discardTitle', 'Discard changes?');
  static String get discardMessage =>
      _t('discardMessage', 'Your changes to this product will be lost.');
  static String get discard =>
      _t('discard', 'Discard');
  static String get keepEditing =>
      _t('keepEditing', 'Keep editing');
  static String get saveFailed =>
      _t('saveFailed', "Couldn't save. Your data is safe; please try again.");
  static String get unitHasFraction =>
      _t('unitHasFraction', 'This product has a fraction in stock (like 1.5). Keep a kg or g unit, '
      'or adjust stock to a whole number first.');
  static String get categoryGone =>
      _t('categoryGone', 'That category was deleted. Choose another.');
  static String lossWarning(String amount) =>
      _tl
          ? TaglishStrings.lossWarning(amount)
          : "Selling price is lower than cost. You'll lose $amount on each sale.";

  // Categories
  static String get addCategory =>
      _t('addCategory', 'Add category');
  static String get renameCategory =>
      _t('renameCategory', 'Rename category');
  static String get deleteCategory =>
      _t('deleteCategory', 'Delete category');
  static String get categoryNameLabel =>
      _t('categoryNameLabel', 'Category name');
  static String get categoryNameHint =>
      _t('categoryNameHint', 'e.g. Drinks');
  static String get categoryNameRequired =>
      _t('categoryNameRequired', 'Enter a category name.');
  static String get categoryNameTooLong =>
      _t('categoryNameTooLong', 'Use 40 characters or fewer.');
  static String get categoryNameInUse =>
      _t('categoryNameInUse', 'You already have a category with this name.');
  static String get noCategoriesTitle =>
      _t('noCategoriesTitle', 'No categories yet');
  static String get noCategoriesMessage =>
      _t('noCategoriesMessage', 'Categories help you filter products, like Drinks or Snacks.');
  static String productCount(int n) =>
      _tl
          ? TaglishStrings.productCount(n)
          : n == 1 ? '1 product' : '$n products';
  static String deleteCategoryMessage(String name, int n) =>
      _tl
          ? TaglishStrings.deleteCategoryMessage(name, n)
          : n == 0
      ? 'Delete "$name"?'
      : 'Delete "$name"? Its ${productCount(n)} will move to Uncategorized.';
  static String get categoryDeleted =>
      _t('categoryDeleted', 'Category deleted');
  static String get delete =>
      _t('delete', 'Delete');
  static String get add =>
      _t('add', 'Add');
  static String get rename =>
      _t('rename', 'Rename');

  // Dashboard
  static String get todaysSales =>
      _t('todaysSales', "Today's sales");
  static String get noSalesToday =>
      _t('noSalesToday', 'No sales yet today');
  static String salesTodaySummary(int count, String profit) =>
      _tl
          ? TaglishStrings.salesTodaySummary(count, profit)
          : '${count == 1 ? '1 sale' : '$count sales'} · gross profit $profit';
  static String get lowStockTile =>
      _t('lowStockTile', 'Low stock');
  static String get outOfStockTile =>
      _t('outOfStockTile', 'Out of stock');
  static String activeProducts(int n) =>
      _tl
          ? TaglishStrings.activeProducts(n)
          : n == 1 ? '1 active product' : '$n active products';
  static String get quickAddProduct =>
      _t('quickAddProduct', 'Add product');
  static String get quickAddStock =>
      _t('quickAddStock', 'Add stock');
  static String get quickReduceStock =>
      _t('quickReduceStock', 'Reduce stock');
  static String get quickRecordSale =>
      _t('quickRecordSale', 'Record sale');
  static String get recentSales =>
      _t('recentSales', 'Recent sales');
  static String get recentStock =>
      _t('recentStock', 'Recent stock activity');
  static String get noRecentSales =>
      _t('noRecentSales', 'No sales yet. Sales you record will show here.');
  static String get noRecentStock =>
      _t('noRecentStock', 'No stock changes yet. Adding products with starting stock shows here.');
  static String itemCount(int n) =>
      _tl
          ? TaglishStrings.itemCount(n)
          : n == 1 ? '1 item' : '$n items';
  static String get reversedTag =>
      _t('reversedTag', 'Reversed');
  static String get firstProductPrompt =>
      _t('firstProductPrompt', 'Add your first product to start tracking stock.');
  static String get loadDashboardFailed =>
      _t('loadDashboardFailed', "Your summary couldn't be loaded.");
  static String comingInPhase(String feature, int phase) =>
      '$feature arrives in Phase $phase.';

  // Inventory: add / reduce stock (I01, I02, I03)
  static String get addStock =>
      _t('addStock', 'Add stock');
  static String get reduceStock =>
      _t('reduceStock', 'Reduce stock');
  static String get recordSale =>
      _t('recordSale', 'Record sale');
  static String currentStock(String qty) =>
      _tl
          ? TaglishStrings.currentStock(qty)
          : 'Current stock: $qty';
  static String get quantityToAdd =>
      _t('quantityToAdd', 'Quantity to add');
  static String get quantityToRemove =>
      _t('quantityToRemove', 'Quantity to remove');
  static String get costThisTime =>
      _t('costThisTime', 'Cost per unit this time');
  static String get costThisTimeHelper =>
      _t('costThisTimeHelper', "Leave it as is if your supplier's price didn't change.");
  static String get updateProductCost =>
      _t('updateProductCost', "Update the product's purchase cost");
  static String get noteLabel =>
      _t('noteLabel', 'Note (optional)');
  static String get restockNoteHint =>
      _t('restockNoteHint', 'e.g. supplier name');
  static String get reduceNoteHint =>
      _t('reduceNoteHint', 'e.g. what happened');
  static String get noteTooLong =>
      _t('noteTooLong', 'Use 120 characters or fewer.');
  static String get reasonLabel =>
      _t('reasonLabel', 'Reason');
  static String get chooseReason =>
      _t('chooseReason', 'Choose a reason.');
  static String get salePriceLabel =>
      _t('salePriceLabel', 'Price per unit for this sale');
  static String saleTotal(String amount) =>
      _tl
          ? TaglishStrings.saleTotal(amount)
          : 'Total: $amount';
  static String newStockWillBe(String qty) =>
      _tl
          ? TaglishStrings.newStockWillBe(qty)
          : 'New stock will be $qty.';
  static String stockWillBe(String qty) =>
      _tl
          ? TaglishStrings.stockWillBe(qty)
          : 'Stock will be $qty.';
  static String get willBeLow =>
      _t('willBeLow', 'This will be low stock.');
  static String get willBeOut =>
      _t('willBeOut', 'This will be out of stock.');
  static String onlyInStock(String qty) =>
      _tl
          ? TaglishStrings.onlyInStock(qty)
          : 'Only $qty in stock.';
  static String notEnoughStock(String name) =>
      _tl
          ? TaglishStrings.notEnoughStock(name)
          : 'Not enough stock of $name. Someone may have just changed it.';
  static String get stockTooHigh =>
      _t('stockTooHigh', 'That would be more than 999,999.999.');

  static String get confirmAddTitle =>
      _t('confirmAddTitle', 'Add stock?');
  static String confirmAdd(String qty, String name, String from, String to) =>
      _tl
          ? TaglishStrings.confirmAdd(qty, name, from, to)
          : 'Add $qty to $name? Stock goes from $from to $to.';
  static String get confirmReduceTitle =>
      _t('confirmReduceTitle', 'Reduce stock?');
  static String confirmReduce(String qty, String name, String reason,
          String from, String to) =>
      _tl
          ? TaglishStrings.confirmReduce(qty, name, reason, from, to)
          : 'Remove $qty of $name ($reason)? Stock goes from $from to $to.';
  static String get confirmSaleTitle =>
      _t('confirmSaleTitle', 'Record this sale?');
  static String confirmSale(
          String qty, String name, String total, String from, String to) =>
      _tl
          ? TaglishStrings.confirmSale(qty, name, total, from, to)
          : 'Sell $qty of $name for $total? Stock goes from $from to $to.';
  static String stockUpdated(String qty) =>
      _tl
          ? TaglishStrings.stockUpdated(qty)
          : 'Stock updated: $qty';
  static String saleRecorded(String no, String total) =>
      _tl
          ? TaglishStrings.saleRecorded(no, total)
          : 'Sale $no recorded: $total';

  static String get chooseProduct =>
      _t('chooseProduct', 'Choose a product');
  static String get noProductsToPick =>
      _t('noProductsToPick', 'No products yet. Add a product first.');
  static String get noPickMatches =>
      _t('noPickMatches', 'No products match your search.');

  // Sales (Phase 8)
  static String get salesTitle =>
      _t('salesTitle', 'Sales');
  static String get rangeToday =>
      _t('rangeToday', 'Today');
  static String get rangeYesterday =>
      _t('rangeYesterday', 'Yesterday');
  static String get rangeWeek =>
      _t('rangeWeek', 'Last 7 days');
  static String get rangeMonth =>
      _t('rangeMonth', 'This month');
  static String get rangeCustom =>
      _t('rangeCustom', 'Custom…');
  static String get chooseRange =>
      _t('chooseRange', 'Show sales for');
  static String salesSummary(int n) =>
      _tl
          ? TaglishStrings.salesSummary(n)
          : n == 1 ? '1 sale' : '$n sales';
  static String get noSalesInPeriod =>
      _t('noSalesInPeriod', 'No sales in this period.');
  static String get noSalesTitle =>
      _t('noSalesTitle', 'No sales');
  static String get loadSalesFailed =>
      _t('loadSalesFailed', "Couldn't load your sales.");

  static String get recordSaleTitle =>
      _t('recordSaleTitle', 'Record sale');
  static String get addProductToSale =>
      _t('addProductToSale', 'Add product');
  static String get saleEmptyHint =>
      _t('saleEmptyHint', 'Add the products the customer bought.');
  static String get quantityShort =>
      _t('quantityShort', 'Qty');
  static String get priceEach =>
      _t('priceEach', 'Price each');
  static String get removeLine =>
      _t('removeLine', 'Remove');
  static String get totalLabel =>
      _t('totalLabel', 'Total');
  static String get cashReceived =>
      _t('cashReceived', 'Cash received');
  static String get cashReceivedHint =>
      _t('cashReceivedHint', 'Optional, to work out change');
  static String get changeLabel =>
      _t('changeLabel', 'Change');
  static String get cashTooLow =>
      _t('cashTooLow', 'Cash received is less than the total.');
  static String get addOneProduct =>
      _t('addOneProduct', 'Add at least one product.');
  static String onlyLeft(String qty, String name) =>
      _tl
          ? TaglishStrings.onlyLeft(qty, name)
          : 'Only $qty of $name left';
  static String get saleSaveFailed =>
      _t('saleSaveFailed', "Couldn't save the sale. Please try again.");
  static String get saleConfirmTitle =>
      _t('saleConfirmTitle', 'Record this sale?');
  static String saleConfirmMessage(int items, String total) =>
      _tl
          ? TaglishStrings.saleConfirmMessage(items, total)
          : '${itemCount(items)}, total $total.';
  static String saleDone(String no) =>
      _tl
          ? TaglishStrings.saleDone(no)
          : 'Sale $no recorded';
  static String get newSale =>
      _t('newSale', 'New sale');
  static String get viewSale =>
      _t('viewSale', 'View sale details');
  static String inStockNow(String qty) =>
      _tl
          ? TaglishStrings.inStockNow(qty)
          : 'In stock: $qty';
  static String stockAfterSale(String now, String after) =>
      _tl
          ? TaglishStrings.stockAfterSale(now, after)
          : 'In stock: $now → $after after this sale';
  static String get stockLeftTitle =>
      _t('stockLeftTitle', 'Stock left');
  static String get stockNowLow =>
      _t('stockNowLow', 'Low');
  static String get stockNowOut =>
      _t('stockNowOut', 'Out');
  static String get done =>
      _t('done', 'Done');
  static String get discardSaleTitle =>
      _t('discardSaleTitle', 'Discard this sale?');
  static String get discardSaleMessage =>
      _t('discardSaleMessage', 'The products you added will be removed. Nothing is saved.');

  static String get saleDetailTitle =>
      _t('saleDetailTitle', 'Sale');
  static String get statusCompleted =>
      _t('statusCompleted', 'Completed');
  static String get statusReversed =>
      _t('statusReversed', 'Reversed');
  static String profitEstimate(String amount) =>
      _tl
          ? TaglishStrings.profitEstimate(amount)
          : 'Estimated gross profit $amount';
  static String reversedBanner(String when, String reason) =>
      _tl
          ? TaglishStrings.reversedBanner(when, reason)
          : 'Reversed on $when. Reason: $reason. Stock was returned.';
  static String get returnTitle =>
      _t('returnTitle', 'Return some items');
  static String get returnHint => _t(
    'returnHint',
    'Type how many of each came back. Their stock goes back, and the sale '
        'is saved again with only what the customer kept.',
  );
  static String returnBought(String qty, String price) => _tl
      ? 'Binili: $qty × $price'
      : 'Bought $qty × $price';
  static String get returnHowMany =>
      _t('returnHowMany', 'How many came back');
  static String returnTooMany(String qty) => _tl
      ? 'Hanggang $qty lang ang nabili.'
      : 'Only $qty were bought.';
  static String get returnRefund => _t('returnRefund', 'Give back to customer');
  static String get returnNewTotal =>
      _t('returnNewTotal', 'New total of the sale');
  static String get returnSave => _t('returnSave', 'Save return');
  static String get returnChooseItems =>
      _t('returnChooseItems', 'Type how many of at least one item came back.');
  static String get returnProductGone => _t(
    'returnProductGone',
    'A product in this sale was deleted. Restore it from the Trash first.',
  );
  static String get returnFailed =>
      _t('returnFailed', "Couldn't save the return. Please try again.");
  static String returnSaved(String no) => _tl
      ? 'Na-save ang return. Bagong resibo: $no'
      : 'Return saved. New receipt: $no';
  static String get reverseSale =>
      _t('reverseSale', 'Reverse sale');
  static String reverseConfirm(String no, int items) =>
      _tl
          ? TaglishStrings.reverseConfirm(no, items)
          : 'Reverse sale $no? The ${itemCount(items)} will be added back to stock. '
      'The sale stays in your history marked as Reversed.';
  static String get reverseReasonLabel =>
      _t('reverseReasonLabel', 'Reason');
  static String get reverseNoteLabel =>
      _t('reverseNoteLabel', 'What happened?');
  static String get reverseNoteRequired =>
      _t('reverseNoteRequired', 'Write a short reason.');
  static String get saleReversed =>
      _t('saleReversed', 'Sale reversed. Stock returned.');
  static String get reverseFailed =>
      _t('reverseFailed', "Couldn't reverse the sale. Please try again.");
  static String get loadSaleFailed =>
      _t('loadSaleFailed', "Couldn't load this sale.");
  static String get saleNotFound =>
      _t('saleNotFound', 'This sale is no longer on this phone.');

  // Reports (Phase 10)
  static String get daily =>
      _t('daily', 'Daily');
  static String get weekly =>
      _t('weekly', 'Weekly');
  static String get monthly =>
      _t('monthly', 'Monthly');
  static String get previousPeriod =>
      _t('previousPeriod', 'Previous period');
  static String get nextPeriod =>
      _t('nextPeriod', 'Next period');
  static String get loadReportsFailed =>
      _t('loadReportsFailed', "Couldn't load your reports.");
  static String get salesRevenue =>
      _t('salesRevenue', 'Sales revenue');
  static String reportUtangLine(String amount) =>
      _tl
          ? TaglishStrings.reportUtangLine(amount)
          : '$amount of these sales are on utang';
  static String reportCollectedLine(String amount) =>
      _tl
          ? TaglishStrings.reportCollectedLine(amount)
          : '$amount utang collected in this period';
  static String salesRevenueCaption(int n) =>
      _tl
          ? TaglishStrings.salesRevenueCaption(n)
          : n == 1 ? 'From 1 sale' : 'From $n sales';
  static String get profitTitle =>
      _t('profitTitle', 'Estimated gross profit');
  static String get profitCaption =>
      _t('profitCaption', 'Revenue minus product cost');
  static String marginCaption(int percent) =>
      _tl
          ? TaglishStrings.marginCaption(percent)
          : '$percent% of revenue';
  static String get aboutProfit =>
      _t('aboutProfit', 'About this number');
  static String get profitExplain =>
      _t('profitExplain', "Gross profit uses the purchase cost saved on each product when it was "
      "sold. If you didn't update a product's cost when your supplier changed "
      "prices, this number will be off. It doesn't include rent, electricity "
      'or other expenses.');
  static String get gotIt =>
      _t('gotIt', 'Got it');
  static String get tapBarHint =>
      _t('tapBarHint', 'Tap a bar to see its amount.');
  static String get chartLabel =>
      _t('chartLabel', 'Sales chart for this period');
  static String get bestSellers =>
      _t('bestSellers', 'Best sellers');
  static String get byRevenue =>
      _t('byRevenue', 'By sales');
  static String get byQuantity =>
      _t('byQuantity', 'By quantity');
  static String soldQty(String qty) =>
      _tl
          ? TaglishStrings.soldQty(qty)
          : '$qty sold';
  static String soldIn(String unitPlural) =>
      _tl
          ? TaglishStrings.soldIn(unitPlural)
          : 'Sold in $unitPlural';
  static String get inventoryValue =>
      _t('inventoryValue', 'Inventory value');
  static String get inventoryValueCaption =>
      _t('inventoryValueCaption', 'What your current stock is worth today.');
  static String get atCost =>
      _t('atCost', 'At cost');
  static String get atSellingPrice =>
      _t('atSellingPrice', 'At selling price');
  static String noCostCount(int n) =>
      _tl
          ? TaglishStrings.noCostCount(n)
          : n == 1
      ? '1 product has no cost set. Tap to fix.'
      : '$n products have no cost set. Tap to fix.';
  static String get reportsLimits =>
      _t('reportsLimits', 'Reports count only sales recorded in TindahanTrack on this account. '
      'Reversed sales are not counted. Profit is an estimate from saved '
      'product costs and does not include other expenses.');
  static String get noCostTitle =>
      _t('noCostTitle', 'Products with no cost');
  static String get noCostHint =>
      _t('noCostHint', 'Add what you paid for these so profit can be estimated.');
  static String get noCostDoneTitle =>
      _t('noCostDoneTitle', 'All costs are set');
  static String get noCostDoneMessage =>
      _t('noCostDoneMessage', 'Every product has a purchase cost, so profit estimates are complete.');

  // Backup file (Phase 10)
  static String get backupFileTitle =>
      _t('backupFileTitle', 'Backup file');
  static String get backupFileHint =>
      _t('backupFileHint', 'A copy of everything on this phone that you can keep in Google Drive, '
      'Messenger or another phone. Photos and your PIN are not included.');
  static String get saveBackup =>
      _t('saveBackup', 'Save a backup file');
  static String get restoreBackup =>
      _t('restoreBackup', 'Restore from backup file');
  static String get backupShareSubject =>
      _t('backupShareSubject', 'TindahanTrack backup');
  static String get backupFailed =>
      _t('backupFailed', "Couldn't create the backup file.");
  static String get restoreWarningTitle =>
      _t('restoreWarningTitle', 'Restore from a backup file?');
  static String get restoreWarningMessage =>
      _t('restoreWarningMessage', 'This will replace all data on this phone with the backup. A safety '
      'copy of your current data will be saved first.');
  static String get chooseFile =>
      _t('chooseFile', 'Choose file');
  static String get restoring =>
      _t('restoring', 'Restoring…');
  static String get restoreSuccess =>
      _t('restoreSuccess', 'Backup restored.');
  static String get restoreNotBackup =>
      _t('restoreNotBackup', "That file isn't a TindahanTrack backup.");
  static String get restoreTooNew =>
      _t('restoreTooNew', 'That backup is from a newer version of TindahanTrack. Update the app first.');
  static String get restoreWrongAccount =>
      _t('restoreWrongAccount', 'That backup belongs to a different account.');
  static String get restoreFailed =>
      _t('restoreFailed', "Couldn't restore. Your data was not changed.");

  // Sync & Backup (Phase 9)
  static String get syncTitle =>
      _t('syncTitle', 'Sync & Backup');
  static String syncWaitingShort(int n) =>
      _tl
          ? TaglishStrings.syncWaitingShort(n)
          : '$n waiting';
  static String get syncSignIn =>
      _t('syncSignIn', 'Sign in to back up');
  static String get statusOnline =>
      _t('statusOnline', 'Online');
  static String get statusOffline =>
      _t('statusOffline', 'Offline. Your data is safe on this phone.');
  static String lastBackedUp(String when) =>
      _tl
          ? TaglishStrings.lastBackedUp(when)
          : 'Last backed up: $when';
  static String get neverBackedUp =>
      _t('neverBackedUp', 'Not backed up yet');
  static String waitingToBackUp(int n) =>
      _tl
          ? TaglishStrings.waitingToBackUp(n)
          : n == 1 ? 'Waiting to back up: 1 change' : 'Waiting to back up: $n changes';
  static String get allBackedUp =>
      _t('allBackedUp', 'Everything on this phone is backed up.');
  static String get syncNow =>
      _t('syncNow', 'Sync now');
  static String get noInternetNow =>
      _t('noInternetNow', 'No internet right now');
  static String get syncDoneMessage =>
      _t('syncDoneMessage', 'Sync finished.');
  static String get syncOfflineMessage =>
      _t('syncOfflineMessage', "Couldn't reach the cloud. Changes will upload when the internet works.");
  static String get syncExplain =>
      _t('syncExplain', 'Your store is saved on this phone first, so it works without signal. '
      'When there is internet, changes are copied to the cloud so you can '
      'restore them on a new phone.');
  static String get signInAgainTitle =>
      _t('signInAgainTitle', 'Sign in again to back up');
  static String get signInAgainMessage =>
      _t('signInAgainMessage', 'Your cloud sign-in has expired. Your data is safe on this phone. '
      'Enter your password to continue backing up.');
  static String get signInAgain =>
      _t('signInAgain', 'Sign in again');
  static String get signInWrongAccount =>
      _t('signInWrongAccount', 'That is a different account. Use the email shown above.');
  static String get signInFailed =>
      _t('signInFailed', "Couldn't sign in. Check your password and internet.");
  static String get problemsTitle =>
      _t('problemsTitle', 'Problems');
  static String get failedRowsHint =>
      _t('failedRowsHint', "The cloud didn't accept these. They stay on this phone and are retried.");
  static String failedRowLabel(String kind, String label) => '$kind: $label';
  static String get conflictsTitle =>
      _t('conflictsTitle', 'Different versions');
  static String get conflictHint =>
      _t('conflictHint', 'This phone and the cloud have different versions. Choose which to keep.');
  static String get keepPhone =>
      _t('keepPhone', "Keep this phone's version");
  static String get keepCloud =>
      _t('keepCloud', 'Keep cloud version');
  static String get onThisPhone =>
      _t('onThisPhone', 'This phone');
  static String get inTheCloud =>
      _t('inTheCloud', 'Cloud');
  static String get conflictResolved =>
      _t('conflictResolved', 'Saved your choice.');
  static String tableKind(String table) =>
      _tl
          ? TaglishStrings.tableKind(table)
          : switch (table) {
        'settings' => 'Store',
        'categories' => 'Category',
        'products' => 'Product',
        'sales' => 'Sale',
        'stock_movements' => 'Stock change',
        'notifications' => 'Alert',
        'customers' => 'Customer',
        'customer_payments' => 'Payment',
        'staff' => 'Staff',
        _ => table,
      };
  static String get syncSettingsSubtitle =>
      _t('syncSettingsSubtitle', 'Cloud backup status');

  // Restore on a new phone
  static String get restoreChecking =>
      _t('restoreChecking', 'Looking for your saved store…');
  static String get restoreOfflineNote =>
      _t('restoreOfflineNote', "No internet, so we couldn't check for a store saved in the cloud. "
      'If you used TindahanTrack before, connect and tap Check again.');
  static String get checkAgain =>
      _t('checkAgain', 'Check again');
  static String get restoreDone =>
      _t('restoreDone', 'Your store was restored from the cloud.');

  // Barcode scanner
  static String get scanBarcode =>
      _t('scanBarcode', 'Scan barcode');
  static String get scanItems =>
      _t('scanItems', 'Scan items');
  static String get scanShort =>
      _t('scanShort', 'Scan');
  static String get scanHint =>
      _t('scanHint', 'Point the camera at the barcode.');
  static String get lightOn =>
      _t('lightOn', 'Turn on light');
  static String get lightOff =>
      _t('lightOff', 'Turn off light');
  static String get typeCode =>
      _t('typeCode', 'Type the code');
  static String get useCode =>
      _t('useCode', 'Use code');
  static String get cameraDenied =>
      _t('cameraDenied', 'Camera permission is off. Allow it in phone settings to scan barcodes.');
  static String get cameraFailed =>
      _t('cameraFailed', "The camera couldn't start. You can type the code instead.");
  static String get barcodeLabel =>
      _t('barcodeLabel', 'Barcode');
  static String get barcodeHint =>
      _t('barcodeHint', 'Scan or type');
  static String get barcodeHelper =>
      _t('barcodeHelper', 'Optional. Scan it once, then scan to sell.');
  static String get barcodeInvalid =>
      _t('barcodeInvalid', 'Use letters and numbers only, up to 64, with no spaces.');
  static String get barcodeInUse =>
      _t('barcodeInUse', 'Another product already uses this barcode.');
  static String barcodeUsedBy(String name) =>
      _tl
          ? TaglishStrings.barcodeUsedBy(name)
          : 'Already used by $name. Use a different barcode.';
  static String scanAdded(String name, String qty, String left, String total) =>
      _tl
          ? TaglishStrings.scanAdded(name, qty, left, total)
          : 'Added $name ($qty). $left left after sale. Total $total';
  static String scanNotFound(String code) =>
      _tl
          ? TaglishStrings.scanNotFound(code)
          : 'No product has barcode $code. Add it to a product first.';
  static String scanArchived(String name) =>
      _tl
          ? TaglishStrings.scanArchived(name)
          : '$name is in the Trash. Restore it to sell it.';
  static String scanOutOfStock(String name) =>
      _tl
          ? TaglishStrings.scanOutOfStock(name)
          : '$name is out of stock.';
  static String barcodeValue(String code) => 'Barcode: $code';

  // Stock alerts (Phase 7)
  static String get alertLowTitle =>
      _t('alertLowTitle', 'Low stock');
  static String get alertOutTitle =>
      _t('alertOutTitle', 'Out of stock');
  static String alertLowMessage(String name, String qty) =>
      _tl
          ? TaglishStrings.alertLowMessage(name, qty)
          : '$name is low: $qty left';
  static String alertOutMessage(String name) =>
      _tl
          ? TaglishStrings.alertOutMessage(name)
          : '$name is out of stock';

  static String get notificationsTitle =>
      _t('notificationsTitle', 'Stock alerts');
  static String get openAlerts =>
      _t('openAlerts', 'Stock alerts');
  static String unreadAlerts(int n) =>
      _tl
          ? TaglishStrings.unreadAlerts(n)
          : n == 1 ? '1 unread stock alert' : '$n unread stock alerts';
  static String get markAllRead =>
      _t('markAllRead', 'Mark all as read');
  static String get allMarkedRead =>
      _t('allMarkedRead', 'All alerts marked as read');
  static String get noAlertsTitle =>
      _t('noAlertsTitle', 'No stock alerts');
  static String get noAlertsMessage =>
      _t('noAlertsMessage', "You'll see a message here when a product is running low.");
  static String get loadAlertsFailed =>
      _t('loadAlertsFailed', "Couldn't load your stock alerts.");
  static String get unreadLabel =>
      _t('unreadLabel', 'Unread');

  // Notification permission step (after store setup)
  static String get permissionTitle =>
      _t('permissionTitle', 'Get stock alerts');
  static String get permissionMessage =>
      _t('permissionMessage', 'TindahanTrack can warn you when a product is running low. '
      'Allow notifications?');
  static String get permissionDetail =>
      _t('permissionDetail', 'Alerts are made on this phone, so they work even without internet. '
      'You can change this anytime in Settings.');
  static String get allowNotifications =>
      _t('allowNotifications', 'Allow notifications');
  static String get notNow =>
      _t('notNow', 'Not now');

  // Settings: notifications
  static String get settingsNotifications =>
      _t('settingsNotifications', 'Notifications');
  static String get lowStockAlerts =>
      _t('lowStockAlerts', 'Low stock alerts');
  static String get lowStockAlertsHint =>
      _t('lowStockAlertsHint', 'Phone notification when a product is running low');
  static String get outOfStockAlerts =>
      _t('outOfStockAlerts', 'Out of stock alerts');
  static String get outOfStockAlertsHint =>
      _t('outOfStockAlertsHint', 'Phone notification when a product runs out');
  static String get notificationPermission =>
      _t('notificationPermission', 'Phone notifications');
  static String get permissionAllowed =>
      _t('permissionAllowed', 'Allowed');
  static String get permissionBlocked =>
      _t('permissionBlocked', 'Turned off. Tap to open phone settings.');
  static String get permissionChecking =>
      _t('permissionChecking', 'Checking…');
  static String get alertsHistoryNote =>
      _t('alertsHistoryNote', 'Turning alerts off stops phone notifications only. '
      'Alerts still appear in the app.');
  static String get alertPrefSaveFailed =>
      _t('alertPrefSaveFailed', "Couldn't save. Please try again.");

  // Config missing (developer setup screen)
  static String get configMissingTitle =>
      _t('configMissingTitle', 'Cloud settings missing');
  static String get configMissingMessage =>
      _t('configMissingMessage', 'Run the app with your Supabase settings:\n\n'
      'flutter run --dart-define-from-file=config/supabase.json\n\n'
      'In VS Code, use the "TindahanTrack (debug)" launch option.');

  // Component gallery (developer review screen)
  static String get galleryTitle =>
      _t('galleryTitle', 'Component gallery');
  static String get gallerySubtitle =>
      _t('gallerySubtitle', 'Review the design system on this phone');

  // Staff (Phase 19)
  static String get staffTitle =>
      _t('staffTitle', 'Staff');
  static String get staffSettingsSubtitle =>
      _t('staffSettingsSubtitle', 'Helpers with their own PIN');
  static String get staffIntro =>
      _t('staffIntro', "Staff open the app with their own PIN. They can sell, scan, check stock, handle utang and take back returned items. They can't see profit or reports, or change products or prices. Every sale and return shows who did it.");
  static String get staffNeedsPinTitle =>
      _t('staffNeedsPinTitle', 'Set your PIN first');
  static String get staffNeedsPinMessage =>
      _t('staffNeedsPinMessage', 'The PIN screen is how the app knows who is using it. Set your own PIN, then add staff.');
  static String get staffEmpty =>
      _t('staffEmpty', 'No staff yet. Tap "Add staff" to give a helper their own PIN.');
  static String get addStaff =>
      _t('addStaff', 'Add staff');
  static String get staffNameLabel =>
      _t('staffNameLabel', 'Name');
  static String get staffPinLabel =>
      _t('staffPinLabel', 'Staff PIN');
  static String get staffPinAgainLabel =>
      _t('staffPinAgainLabel', 'Type the PIN again');
  static String get staffPinsDontMatch =>
      _t('staffPinsDontMatch', "The PINs don't match.");
  static String get staffNameNeeded =>
      _t('staffNameNeeded', 'Type a name (up to 40 letters).');
  static String get staffNameTaken =>
      _t('staffNameTaken', 'You already have staff with this name.');
  static String get staffPinTaken =>
      _t('staffPinTaken', 'This PIN is already used by you or other staff. Choose another.');
  static String get staffTooMany =>
      _t('staffTooMany', 'You can have up to 10 staff.');
  static String get staffAdded =>
      _t('staffAdded', 'Staff added. They can now open the app with their PIN.');
  static String get removeStaff =>
      _t('removeStaff', 'Remove');
  static String get removeStaffTitle =>
      _t('removeStaffTitle', 'Remove staff?');
  static String get staffRemoved =>
      _t('staffRemoved', 'Removed. Their PIN no longer works.');
  static String get staffLock =>
      _t('staffLock', 'Lock');
  static String get staffPinLengthNote =>
      _t('staffPinLengthNote', 'If you change your PIN to a different number of digits, remove and add your staff again.');
  static String staffModeBar(String name) =>
      _tl
          ? TaglishStrings.staffModeBar(name)
          : 'Staff: $name';
  static String soldBy(String name) =>
      _tl
          ? TaglishStrings.soldBy(name)
          : 'Sold by $name';
  static String staffToday(int count, String total) =>
      _tl
          ? TaglishStrings.staffToday(count, total)
          : count == 0 ? 'No sales today' : '$count sale${count == 1 ? '' : 's'} today · $total';
  static String staffPinHint(int digits) =>
      _tl
          ? TaglishStrings.staffPinHint(digits)
          : '$digits digits, same length as your PIN';
  static String removeStaffMessage(String name) =>
      _tl
          ? TaglishStrings.removeStaffMessage(name)
          : '$name can no longer open the app. Their past sales stay in your records.';
  static String scanNotLinkedStaff(String code) =>
      _tl
          ? TaglishStrings.scanNotLinkedStaff(code)
          : "Barcode $code isn't linked to a product yet. Search the product by name, and ask the owner to link it.";

  // Passwords (Phase 20)
  static String get passwordNeedsSymbol =>
      _t('passwordNeedsSymbol', "Add a symbol, like @ # ! or \$.");
  static String get forgotPassword =>
      _t('forgotPassword', "Forgot password?");
  static String get resetTitle =>
      _t('resetTitle', "Reset password");
  static String get resetIntro =>
      _t('resetIntro', "Type your account email. We'll send you a code to make a new password.");
  static String get sendCode =>
      _t('sendCode', "Send reset email");
  static String get codeLabel =>
      _t('codeLabel', "Code from the email");
  static String get codeInvalid =>
      _t('codeInvalid', "Type the code from the email (numbers only).");
  static String get newPasswordLabel =>
      _t('newPasswordLabel', "New password");
  static String get confirmNewPasswordLabel =>
      _t('confirmNewPasswordLabel', "Type the new password again");
  static String get saveNewPassword =>
      _t('saveNewPassword', "Save new password");
  static String get resendCode =>
      _t('resendCode', "Send again");
  static String get changePasswordTitle =>
      _t('changePasswordTitle', "Change password");
  static String get changePasswordSubtitle =>
      _t('changePasswordSubtitle', "Needs internet");
  static String get currentPasswordLabel =>
      _t('currentPasswordLabel', "Current password");
  static String get passwordChanged =>
      _t('passwordChanged', "Password changed. Use the new one the next time you sign in on any phone.");
  static String get signInStaffHint =>
      _t('signInStaffHint', "Staff: don't type your PIN here. The owner signs in once; then you use your PIN.");
  static String resetCodeSent(String email) =>
      _tl
          ? TaglishStrings.resetCodeSent(email)
          : 'We sent a code to $email. It can take a minute. Check Spam too.';
  static String get resetLinkHow =>
      _t('resetLinkHow', "Open that email on THIS phone and tap \"Reset password\". TindahanTrack opens so you can choose a new password.");
  static String get typeCodeInstead =>
      _t('typeCodeInstead', "The email has a number code instead");
  static String get newPasswordTitle =>
      _t('newPasswordTitle', "Choose a new password");
  static String resetLinkSent(String email) =>
      _tl
          ? TaglishStrings.resetLinkSent(email)
          : 'We sent an email to $email. It can take a minute. Check Spam too.';
  static String newPasswordFor(String email) =>
      _tl
          ? TaglishStrings.newPasswordFor(email)
          : 'Type a new password for $email.';

  // Scanner quantity (Phase 21)
  static String get howMany =>
      _t('howMany', 'How many?');
  static String get howManyError =>
      _t('howManyError', 'Type a number from 1 to 9999.');
  static String get ok =>
      _t('ok', 'OK');
  static String howManyLabel(String current) =>
      _tl
          ? TaglishStrings.howManyLabel(current)
          : 'Now: $current';
  static String scanRemoved(String name) =>
      _tl
          ? TaglishStrings.scanRemoved(name)
          : 'Removed $name from the sale.';

  // Sales list (Phase 21)
  static String get showFewerSales =>
      _t('showFewerSales', 'Show fewer');
  static String seeAllSales(int n) =>
      _tl
          ? TaglishStrings.seeAllSales(n)
          : 'See all $n sales';

  // Home look (Phase 22)
  static String get roleOwner =>
      _t('roleOwner', 'Store Owner');
  static String get roleStaff =>
      _t('roleStaff', 'Staff');
  static String grossProfitLine(String profit) =>
      _tl
          ? TaglishStrings.grossProfitLine(profit)
          : 'gross profit $profit';

  // Customer on every sale (Phase 23)
  static String get customerOptional =>
      _t('customerOptional', 'Customer (optional)');
  static String get customerOptionalHint =>
      _t('customerOptionalHint', 'Tap to choose who is buying');
  static String get utangChooseCustomerTop =>
      _t('utangChooseCustomerTop', 'Choose the customer at the top for utang.');
  static String get removeCustomerFromSale =>
      _t('removeCustomerFromSale', 'Remove customer');
  static String get paidCashTag =>
      _t('paidCashTag', 'Paid cash');
  static String customerReceiptLine(String name) =>
      _tl
          ? TaglishStrings.customerReceiptLine(name)
          : 'Customer: $name';
  static String utangFor(String name) =>
      _tl
          ? TaglishStrings.utangFor(name)
          : 'On utang for $name.';

  // Sales list filter and cash history (Phase 23)
  static String get hideReversedSales =>
      _t('hideReversedSales', 'Hide reversed sales');
  static String cashSaleLine(String no) =>
      _tl
          ? TaglishStrings.cashSaleLine(no)
          : 'Bought, paid cash ($no)';
}
