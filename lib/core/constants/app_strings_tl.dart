import '../../models/enums.dart';
import '../../services/auth_service.dart' show AuthFailure;
import '../utils/parse_result.dart';

/// Taglish texts. Keys and function names match [AppStrings]; anything
/// missing here shows in English. Texts made from other texts (like
/// stockStateLabel) follow automatically.
const Map<String, String> taglishTexts = {
  // Navigation and common
  'navHome': 'Home',
  'navProducts': 'Produkto',
  'navSales': 'Benta',
  'navReports': 'Reports',
  'navSettings': 'Settings',
  'cancel': 'Kanselahin',
  'tryAgain': 'Subukan ulit',
  'seeAll': 'Tingnan lahat',
  'showDetails': 'Ipakita ang detalye',
  'hideDetails': 'Itago ang detalye',
  'saving': 'Sine-save',
  'increase': 'Dagdagan',
  'decrease': 'Bawasan',
  'stockAvailable': 'May stock',
  'stockLow': 'Paubos na',
  'stockOut': 'Ubos na',
  'genericErrorTitle': 'May nagkaproblema',
  'genericErrorMessage': 'Ligtas ang data mo sa phone na ito. Subukan ulit.',
  'syncBackedUpPrefix': 'Naka-backup',
  'syncSyncing': 'Nagba-backup...',
  'syncProblem': 'Problema sa sync',

  // Welcome and sign in
  'welcomeTagline': 'Bantayan ang stock at benta mo, kahit walang signal.',
  'getStarted': 'Magsimula',
  'haveAccount': 'May account na ako',
  'createAccountTitle': 'Gumawa ng account',
  'signInTitle': 'Mag-sign in',
  'createAccountIntro':
      'Ang account mo ang nagtatago ng backup ng tindahan mo sa cloud.',
  'signInIntro': 'Welcome back! Mag-sign in sa tindahan mo.',
  'emailLabel': 'Email',
  'passwordLabel': 'Password',
  'confirmPasswordLabel': 'Ulitin ang password',
  'passwordHelper': 'Hindi bababa sa 8 characters, may simbolo gaya ng @ # !',
  'createAccountButton': 'Gumawa ng account',
  'signInButton': 'Mag-sign in',
  'switchToSignIn': 'May account na? Mag-sign in',
  'switchToCreate': 'Bago ka dito? Gumawa ng account',
  'showPassword': 'Ipakita ang password',
  'hidePassword': 'Itago ang password',
  'oneTimeInternet':
      'Kailangan ng internet minsan para i-setup ang account. Pagkatapos '
      'nito, gagana na kahit offline.',
  'emailInvalid': 'Maglagay ng tamang email address.',
  'passwordTooShort': 'Gumamit ng hindi bababa sa 8 characters.',
  'passwordsDontMatch': 'Hindi magkapareho ang password.',
  'passwordRequired': 'Ilagay ang password mo.',

  // PIN
  'pinOfferTitle': 'Lagyan ng PIN ang app?',
  'pinOfferMessage':
      'Hindi mabubuksan ng iba ang records ng tindahan mo kung may PIN. '
      'Puwede mo itong palitan anytime sa Settings.',
  'setPin': 'Maglagay ng PIN',
  'skipForNow': 'Mamaya na lang',
  'enterNewPin': 'Pumili ng PIN',
  'confirmNewPin': 'Ilagay ulit ang parehong PIN',
  'pinsDontMatch': 'Hindi magkapareho ang PIN. Subukan ulit.',
  'pinDigits4': '4 na numero',
  'pinDigits6': '6 na numero',
  'pinSaved': 'Naka-set na ang PIN',
  'pinRemoved': 'Tinanggal ang PIN',
  'enterPin': 'Ilagay ang PIN mo',
  'forgotPin': 'Nakalimutan ang PIN?',
  'forgotPinTitle': 'Tanggalin ang PIN',
  'forgotPinMessage':
      'Ilagay ang password ng account mo para matanggal ang PIN. '
      'Kailangan ng internet.',
  'removePinButton': 'Tanggalin ang PIN',
  'pinRemovedAfterReset':
      'Tinanggal ang PIN. Puwede kang maglagay ng bago sa Settings.',

  // Settings
  'settingsSecurity': 'Seguridad',
  'settingsAccount': 'Account',
  'settingsDeveloper': 'Developer',
  'changePin': 'Palitan ang PIN',
  'pinOnSubtitle': 'Hihingin ng app ang PIN tuwing bubuksan.',
  'pinOffSubtitle': 'Kahit sino na may hawak ng phone ay makakabukas.',
  'removePinConfirmTitle': 'Tanggalin ang PIN?',
  'removePinConfirmMessage':
      'Kahit sino na may hawak ng phone ay makakabukas ng TindahanTrack.',
  'signOut': 'Mag-sign out',
  'signOutConfirmTitle': 'Mag-sign out?',
  'signOutConfirmMessage':
      'Kailangan mo ng internet para mag-sign in ulit. Matatanggal ang PIN '
      'sa phone na ito.',
  'cloudConnected': 'Naka-sign in para sa cloud backup',
  'cloudWaiting': 'Magba-backup ulit pag may internet na',
  'storeSetupTitle': 'Ang tindahan mo',
  'storeSetupHeading': 'Ano ang pangalan ng tindahan mo?',
  'storeNameLabel': 'Pangalan ng tindahan',
  'storeNameHelper':
      'Makikita ito sa Home at Reports. Puwede mong palitan mamaya.',
  'storeNameHint': 'hal. Tindahan ni Aling Nena',
  'storeNameRequired': 'Ilagay ang pangalan ng tindahan.',
  'storeNameTooLong': 'Hanggang 60 characters lang.',
  'storeNameNeedsLetters':
      'Gumamit ng pangalan na may letra, gaya ng Tindahan ni Aling Nena.',
  'continueButton': 'Tuloy',
  'storeSaveFailed': 'Hindi na-save ang pangalan. Subukan ulit.',
  'sessionOpenFailedTitle': 'Hindi mabuksan ang data ng tindahan',
  'sessionOpenFailedMessage':
      'Walang nabura. Isara at buksan ulit ang app, o subukan ngayon.',
  'settingsStore': 'Tindahan',
  'editStoreName': 'Palitan ang pangalan ng tindahan',
  'save': 'I-save',
  'storeNameSaved': 'Na-save ang pangalan ng tindahan',

  // Products
  'searchProducts': 'Hanapin ang produkto',
  'clearSearch': 'Burahin ang hinahanap',
  'filterAll': 'Lahat',
  'filterLow': 'Paubos na',
  'filterOut': 'Ubos na',
  'filterAvailable': 'May stock',
  'allCategories': 'Lahat ng kategorya',
  'uncategorized': 'Walang kategorya',
  'addProduct': 'Magdagdag ng produkto',
  'categoriesTitle': 'Mga kategorya',
  'archivedProductsTitle': 'Basurahan',
  'noProductsTitle': 'Wala pang produkto',
  'noProductsMessage':
      'Idagdag ang unang produkto mo para masimulan ang pagbantay ng stock.',
  'noMatchesMessage': 'Subukan ang ibang hinahanap, o i-clear ang filters.',
  'clearFilters': 'I-clear ang filters',
  'noArchivedTitle': 'Walang laman ang Basurahan',
  'noArchivedMessage':
      'Dito napupunta ang mga dine-delete mo. Puwede mong ibalik, o '
      'burahin nang tuluyan.',
  'loadProductsFailed': 'Hindi ma-load ang mga produkto.',
  'productDetails': 'Detalye ng produkto',
  'editProduct': 'I-edit ang produkto',
  'archiveProduct': 'I-delete',
  'deleteProductTitle': 'I-delete ang produktong ito?',
  'restoreProduct': 'Ibalik',
  'sellingPriceLabel': 'Presyo',
  'purchaseCostLabel': 'Puhunan',
  'profitPerUnit': 'Tubo bawat isa',
  'costNotSet': 'Walang puhunan',
  'unitLabel': 'Unit',
  'categoryLabel': 'Kategorya',
  'lastUpdated': 'Huling binago',
  'stockHistory': 'Kasaysayan ng stock',
  'noStockHistory':
      'Wala pang galaw ang stock. Dito lalabas ang restock at benta.',
  'showMore': 'Ipakita pa',
  'noAlertLevel': 'Walang alert kapag paubos',
  'productArchived': 'Nilipat sa Basurahan',
  'productRestored': 'Naibalik ang produkto',
  'productNotFound': 'Wala na ang produktong ito.',
  'archivedBanner':
      'Nasa Basurahan ang produktong ito. Nakatago ito sa listahan at alerts.',
  'deleteForever': 'Burahin nang tuluyan',
  'deleteForeverTitle': 'Burahin nang tuluyan?',
  'productDeletedForever': 'Nabura nang tuluyan',
  'deletedForeverBanner':
      'Nabura nang tuluyan ang produktong ito. Nasa reports pa rin ang mga '
      'dating benta nito.',
  'emptyTrash': 'Linisin ang Basurahan',
  'emptyTrashTitle': 'Linisin ang Basurahan?',
  'trashEmptied': 'Nalinis ang Basurahan',
  'trashSubtitle': 'Mga na-delete na puwedeng ibalik',
  'addProductTitle': 'Magdagdag ng produkto',
  'productNameLabel': 'Pangalan ng produkto',
  'productNameHint': 'hal. Coke Mismo 290ml',
  'productNameRequired': 'Ilagay ang pangalan ng produkto.',
  'productNameTooLong': 'Hanggang 80 characters lang.',
  'productNameInUse': 'May ibang produkto na may ganitong pangalan.',
  'unitRequired': 'Pumili ng unit.',
  'sellingPriceRequiredLabel': 'Presyo',
  'purchaseCostHelper':
      'Bayad mo sa supplier bawat isa. Para matantiya ang tubo.',
  'startingStockLabel': 'Simulang stock',
  'startingStockHelper': 'Ilan ang meron ka ngayon. Iwanang blangko kung 0.',
  'alertAtLabel': 'I-alert ako kapag',
  'alertAtHelper': 'Sasabihan ka kapag ganito na lang o mas kaunti ang stock.',
  'noCategory': 'Walang kategorya',
  'newCategoryOption': 'Bagong kategorya',
  'photoLabel': 'Litrato (opsyonal)',

  // Utang
  'utangTitle': 'Utang',
  'utangSettingsSubtitle': 'Mga suki na may listahan',
  'utangHomeEmpty': 'Ilista ang mga suki na umuutang',
  'utangTotalLabel': 'Kabuuang utang',
  'utangBalanceLabel': 'Utang ngayon',
  'utangOverLimitShort': 'Lampas sa limit',
  'utangPaidUp': 'Bayad na',
  'utangHistory': 'Kasaysayan',
  'utangNoHistory': 'Wala pa.',
  'utangPaymentLine': 'Bayad',
  'voidedTag': 'Kinansela',
  'paidWith': 'Paano binayaran',
  'paidCash': 'Cash',
  'paidUtang': 'Utang',
  'utangForWho': 'Sino ang bumibili?',
  'utangChooseCustomer': 'Piliin ang suki',
  'choose': 'Pumili',
  'change': 'Palitan',
  'addCustomer': 'Magdagdag ng suki',
  'editCustomer': 'I-edit ang suki',
  'saveCustomer': 'I-save ang suki',
  'removeCustomer': 'Tanggalin ang suki',
  'removeCustomerTitle': 'Tanggalin ang suking ito?',
  'customerStillOwes':
      'May utang pa ang suking ito. I-record muna ang bayad niya.',
  'customerNotFound': 'Hindi makita ang suki',
  'customerName': 'Pangalan',
  'customerPhone': 'Phone (opsyonal)',
  'creditLimit': 'Limit ng utang (opsyonal)',
  'creditLimitHelper': 'Sasabihan ka ng app kapag lumampas dito ang utang.',
  'noteOptional': 'Note (opsyonal)',
  'customerSearchHint': 'Hanapin o i-type ang bagong pangalan',
  'customerNameFirst': 'I-type muna ang pangalan ng suki.',
  'customerNameTaken': 'May suki na may ganitong pangalan.',
  'customerNameRequired': 'Ilagay ang pangalan (hanggang 60 letra).',
  'customerPhoneTooLong': 'Hanggang 20 characters lang.',
  'noCustomersTitle': 'Wala pang suki',
  'noCustomersYet':
      'Kapag may umutang, piliin ang "Utang" sa Record sale at i-type ang '
      'pangalan niya.',
  'recordPayment': 'I-record ang bayad',
  'sendReminder': 'Magpadala ng paalala',
  'paymentAmount': 'Halagang binayad',
  'paymentSaved': 'Na-record ang bayad.',
  'paymentVoided': 'Kinansela ang bayad.',
  'voidPayment': 'Kanselahin ang bayad',
  'voidPaymentTitle': 'Kanselahin ang bayad na ito?',
  'syncNotSetUp':
      'May bagong features na hindi pa naka-backup: patakbuhin ang '
      'pinakabagong update sa supabase/migrations sa Supabase. Ligtas ang '
      'data nila sa phone na ito.',

  // Tingi
  'packSwitch': 'May pakete (tingi)',
  'packNameLabel': 'Tawag sa pakete',
  'packNameHint': 'kahon, pakete, ream...',
  'packNameHelper': 'Ano ang tawag mo sa isang pakete',
  'packWord': 'pakete',
  'packPriceLabel': 'Presyo ng buong pakete',
  'packPriceHelper': 'Opsyonal, kung mas mura kapag buong pakete',
  'packNameRequired': 'Ilagay ang tawag sa pakete, gaya ng "kahon".',
  'packNameTooLong': 'Hanggang 20 letra lang.',
  'packInvalid': 'Tingnan ulit ang detalye ng pakete.',
  'packLabel': 'Pakete',

  // Restock
  'restockTitle': 'Listahan ng bibilhin',
  'restockSubtitle': 'Ano ang bibilhin: paubos at ubos na',
  'restockOut': 'Ubos na',
  'restockBuy': 'Bilhin',
  'restockShare': 'I-share ang listahan',
  'restockEmptyTitle': 'Walang kailangang bilhin',
  'restockEmptyMessage': 'Walang paubos o ubos na produkto ngayon.',

  // Edit prices
  'pricesTitle': 'Baguhin ang presyo',
  'pricesSubtitle': 'Presyo at puhunan ng maraming produkto',
  'pricesPrice': 'Presyo',
  'pricesCost': 'Puhunan',
  'pricesSave': 'I-save ang presyo',
  'pricesConfirmMessage':
      'Bagong presyo na sa susunod na benta. Hindi magbabago ang dating benta.',
  'pricesNothingChanged': 'Walang binagong presyo.',
  'pricesFixFirst': 'Ayusin muna ang mga presyong naka-pula.',
  'pricesDiscardMessage': 'Mawawala ang mga presyong binago mo.',
  'pricesRaise': 'Taasan lahat ng nakikita',
  'pricesRaiseAmount': 'Halaga',
  'pricesApply': 'Gamitin',

  // Quick sale
  'quickSaleTitle': 'Quick sale',
  'quickSaleSubtitle': 'Tapusin ang benta mula sa scanner, walang confirm',
  'finishSale': 'Tapusin ang benta',

  // Count stock
  'countTitle': 'Bilangin ang stock',
  'countHint':
      'I-type kung ilan ang nasa estante ngayon. Iwanang blangko para '
      'laktawan.',
  'countBadNumber': 'Tingnan ang numerong ito',
  'countSave': 'I-save ang bilang',
  'countConfirmMessage':
      'Mase-save bawat isa sa kasaysayan ng stock bilang "Stock count".',
  'countNothingChanged': 'Walang ise-save: tugma lahat ng bilang.',
  'countFixNumbers': 'Ayusin muna ang mga numerong naka-pula.',
  'countDiscardTitle': 'Umalis nang hindi nagse-save?',
  'countDiscardMessage': 'Mawawala ang mga bilang na tinype mo.',
  'noMatchingProducts': 'Walang tugmang produkto.',

  // Link barcodes and import
  'linkBarcodesTitle': 'I-link ang barcode',
  'importTitle': 'Mag-import ng produkto',
  'importSettingsSubtitle': 'Magdagdag ng maraming produkto mula sa listahan',
  'importHowTitle': 'Magdagdag ng maraming produkto',
  'importHowBody':
      'Gumawa ng listahan sa Excel o Google Sheets na may ganitong columns, '
      'i-save bilang CSV file, at piliin dito.',
  'importHowNote':
      'Pangalan, unit at presyo lang ang kailangan. Units: pcs, packs, '
      'bottles, boxes, sachets, kg, g. Kusang gagawin ang mga kategorya.',
  'importChooseFile': 'Pumili ng file',
  'importOtherFile': 'Pumili ng ibang file',
  'importAnotherFile': 'Mag-import ulit',
  'importReadFailed': 'Hindi mabasa ang file na iyon.',
  'importExistingNote': 'Hindi na idadagdag ulit ang mga produktong meron na.',
  'importAfterNote':
      'Tingnan ang presyo at magdagdag ng stock pag nabilang mo na. '
      'Naka-backup lahat gaya ng ibang pagbabago.',

  // Owner and streak
  'ownerPhoto': 'Ang litrato mo',
  'ownerPhotoHint':
      'Ilagay ang litrato mo para sa\'yo talaga ang app. Sa phone lang ito.',
  'streakDoneToday': 'May benta ka na ngayon. Galing!',
  'streakKeepItUp': 'Mag-record ng benta ngayon para tuloy ang streak!',
  'streakStart': 'Mag-record ng benta ngayon para magsimula ng streak.',
  'takePhoto': 'Kumuha ng litrato',
  'choosePhoto': 'Pumili ng litrato',
  'removePhoto': 'Tanggalin ang litrato',
  'photoFailed': 'Hindi nailagay ang litrato. Subukan ulit.',

  // Product form
  'saveProduct': 'I-save ang produkto',
  'productSaved': 'Na-save ang produkto',
  'discardTitle': 'Itapon ang mga binago?',
  'discardMessage': 'Mawawala ang mga binago mo sa produktong ito.',
  'discard': 'Itapon',
  'keepEditing': 'Ituloy ang pag-edit',
  'saveFailed': 'Hindi na-save. Ligtas ang data mo; subukan ulit.',
  'unitHasFraction':
      'May hati ang stock ng produktong ito (gaya ng 1.5). Gumamit ng kg o '
      'g, o gawing buo muna ang stock.',
  'categoryGone': 'Na-delete ang kategoryang iyon. Pumili ng iba.',

  // Categories
  'addCategory': 'Magdagdag ng kategorya',
  'renameCategory': 'Palitan ang pangalan',
  'deleteCategory': 'I-delete ang kategorya',
  'categoryNameLabel': 'Pangalan ng kategorya',
  'categoryNameHint': 'hal. Inumin',
  'categoryNameRequired': 'Ilagay ang pangalan ng kategorya.',
  'categoryNameTooLong': 'Hanggang 40 characters lang.',
  'categoryNameInUse': 'May kategorya ka na na ganito ang pangalan.',
  'noCategoriesTitle': 'Wala pang kategorya',
  'noCategoriesMessage':
      'Nakakatulong ang kategorya sa paghanap ng produkto, gaya ng Inumin o '
      'Chichirya.',
  'categoryDeleted': 'Na-delete ang kategorya',
  'delete': 'I-delete',
  'add': 'Idagdag',
  'rename': 'Palitan',

  // Home
  'todaysSales': 'Benta ngayon',
  'noSalesToday': 'Wala pang benta ngayon',
  'lowStockTile': 'Paubos na',
  'outOfStockTile': 'Ubos na',
  'quickAddProduct': 'Bagong produkto',
  'quickAddStock': 'Dagdag stock',
  'quickReduceStock': 'Bawas stock',
  'quickRecordSale': 'Record sale',
  'recentSales': 'Mga huling benta',
  'recentStock': 'Mga huling galaw ng stock',
  'noRecentSales': 'Wala pang benta. Dito lalabas ang mga benta mo.',
  'noRecentStock':
      'Wala pang galaw ang stock. Dito lalabas kapag nagdagdag ka ng produkto.',
  'reversedTag': 'Binawi',
  'firstProductPrompt':
      'Idagdag ang unang produkto mo para masimulan ang pagbantay ng stock.',
  'loadDashboardFailed': 'Hindi ma-load ang buod mo.',

  // Stock sheets
  'addStock': 'Dagdag stock',
  'reduceStock': 'Bawas stock',
  'recordSale': 'Record sale',
  'quantityToAdd': 'Ilan ang idadagdag',
  'quantityToRemove': 'Ilan ang babawasin',
  'costThisTime': 'Puhunan bawat isa ngayon',
  'costThisTimeHelper': 'Iwanan kung hindi nagbago ang presyo ng supplier.',
  'updateProductCost': 'Palitan ang puhunan ng produkto',
  'noteLabel': 'Note (opsyonal)',
  'restockNoteHint': 'hal. pangalan ng supplier',
  'reduceNoteHint': 'hal. ano ang nangyari',
  'noteTooLong': 'Hanggang 120 characters lang.',
  'reasonLabel': 'Dahilan',
  'chooseReason': 'Pumili ng dahilan.',
  'salePriceLabel': 'Presyo bawat isa sa bentang ito',
  'willBeLow': 'Magiging paubos na ito.',
  'willBeOut': 'Mauubos na ito.',
  'stockTooHigh': 'Lalampas ito sa 999,999.999.',
  'confirmAddTitle': 'Magdagdag ng stock?',
  'confirmReduceTitle': 'Magbawas ng stock?',
  'confirmSaleTitle': 'I-record ang bentang ito?',
  'chooseProduct': 'Pumili ng produkto',
  'noProductsToPick': 'Wala pang produkto. Magdagdag muna.',
  'noPickMatches': 'Walang tugmang produkto sa hinahanap mo.',

  // Sales
  'salesTitle': 'Benta',
  'rangeToday': 'Ngayon',
  'rangeYesterday': 'Kahapon',
  'rangeWeek': 'Huling 7 araw',
  'rangeMonth': 'Ngayong buwan',
  'rangeCustom': 'Pumili…',
  'chooseRange': 'Ipakita ang benta ng',
  'noSalesInPeriod': 'Walang benta sa panahong ito.',
  'noSalesTitle': 'Walang benta',
  'loadSalesFailed': 'Hindi ma-load ang mga benta.',
  'recordSaleTitle': 'Record sale',
  'addProductToSale': 'Magdagdag',
  'saleEmptyHint': 'Idagdag ang mga binili ng customer.',
  'quantityShort': 'Ilan',
  'priceEach': 'Presyo bawat isa',
  'removeLine': 'Tanggalin',
  'totalLabel': 'Kabuuan',
  'cashReceived': 'Tinanggap na pera',
  'cashReceivedHint': 'Opsyonal, para makita ang sukli',
  'changeLabel': 'Sukli',
  'cashTooLow': 'Kulang ang tinanggap na pera.',
  'addOneProduct': 'Magdagdag ng kahit isang produkto.',
  'saleSaveFailed': 'Hindi na-save ang benta. Subukan ulit.',
  'saleConfirmTitle': 'I-record ang bentang ito?',
  'newSale': 'Bagong benta',
  'viewSale': 'Tingnan ang detalye',
  'stockLeftTitle': 'Natitirang stock',
  'stockNowLow': 'Paubos',
  'stockNowOut': 'Ubos',
  'done': 'Tapos',
  'discardSaleTitle': 'Itapon ang bentang ito?',
  'discardSaleMessage':
      'Matatanggal ang mga idinagdag mong produkto. Walang mase-save.',
  'saleDetailTitle': 'Benta',
  'statusCompleted': 'Tapos na',
  'statusReversed': 'Binawi',
  'reverseSale': 'Bawiin ang benta',
  'reverseReasonLabel': 'Dahilan',
  'reverseNoteLabel': 'Ano ang nangyari?',
  'reverseNoteRequired': 'Magsulat ng maikling dahilan.',
  'saleReversed': 'Binawi ang benta. Naibalik ang stock.',
  'reverseFailed': 'Hindi nabawi ang benta. Subukan ulit.',
  'loadSaleFailed': 'Hindi ma-load ang bentang ito.',
  'saleNotFound': 'Wala na sa phone na ito ang bentang ito.',

  // Reports
  'daily': 'Araw-araw',
  'weekly': 'Lingguhan',
  'monthly': 'Buwanan',
  'previousPeriod': 'Nakaraan',
  'nextPeriod': 'Susunod',
  'loadReportsFailed': 'Hindi ma-load ang reports.',
  'salesRevenue': 'Kabuuang benta',
  'profitTitle': 'Tantiyang tubo',
  'profitCaption': 'Benta bawas puhunan',
  'aboutProfit': 'Tungkol sa numerong ito',
  'profitExplain':
      'Ginagamit ng tubo ang puhunang naka-save sa produkto noong naibenta '
      'ito. Kung hindi mo pinalitan ang puhunan nang nagbago ang presyo ng '
      'supplier, mali ang numerong ito. Hindi kasama ang upa, kuryente at '
      'iba pang gastos.',
  'gotIt': 'Sige',
  'tapBarHint': 'Pindutin ang bar para makita ang halaga.',
  'chartLabel': 'Chart ng benta sa panahong ito',
  'bestSellers': 'Pinakamabenta',
  'byRevenue': 'Ayon sa benta',
  'byQuantity': 'Ayon sa dami',
  'inventoryValue': 'Halaga ng stock',
  'inventoryValueCaption': 'Magkano ang halaga ng stock mo ngayon.',
  'atCost': 'Ayon sa puhunan',
  'atSellingPrice': 'Ayon sa presyo',
  'reportsLimits':
      'Benta lang na na-record sa TindahanTrack ang bilang dito. Hindi '
      'kasama ang binawing benta. Tantiya lang ang tubo mula sa puhunan at '
      'hindi kasama ang ibang gastos.',
  'noCostTitle': 'Mga produktong walang puhunan',
  'noCostHint': 'Ilagay ang ibinayad mo para matantiya ang tubo.',
  'noCostDoneTitle': 'Kumpleto ang puhunan',
  'noCostDoneMessage': 'May puhunan lahat ng produkto, kaya kumpleto ang tubo.',

  // Backup and sync
  'backupFileTitle': 'Backup file',
  'backupFileHint':
      'Kopya ng lahat sa phone na ito na puwede mong itago sa Google Drive, '
      'Messenger o ibang phone. Hindi kasama ang litrato at PIN.',
  'saveBackup': 'Gumawa ng backup file',
  'restoreBackup': 'Ibalik mula sa backup file',
  'backupShareSubject': 'TindahanTrack backup',
  'backupFailed': 'Hindi nagawa ang backup file.',
  'restoreWarningTitle': 'Ibalik mula sa backup file?',
  'restoreWarningMessage':
      'Papalitan nito ang lahat ng data sa phone ng laman ng backup. '
      'Magse-save muna ng kopya ng kasalukuyang data mo.',
  'chooseFile': 'Pumili ng file',
  'restoring': 'Ibinabalik…',
  'restoreSuccess': 'Naibalik ang backup.',
  'restoreNotBackup': 'Hindi TindahanTrack backup ang file na iyon.',
  'restoreTooNew':
      'Galing sa mas bagong TindahanTrack ang backup. I-update muna ang app.',
  'restoreWrongAccount': 'Sa ibang account ang backup na iyon.',
  'restoreFailed': 'Hindi naibalik. Walang nagbago sa data mo.',
  'syncTitle': 'Sync at Backup',
  'syncSignIn': 'Mag-sign in para mag-backup',
  'statusOnline': 'Online',
  'statusOffline': 'Offline. Ligtas ang data mo sa phone na ito.',
  'neverBackedUp': 'Hindi pa naka-backup',
  'allBackedUp': 'Naka-backup lahat ng nasa phone na ito.',
  'syncNow': 'I-sync ngayon',
  'noInternetNow': 'Walang internet ngayon',
  'syncDoneMessage': 'Tapos ang sync.',
  'syncOfflineMessage':
      'Hindi maabot ang cloud. Mag-a-upload ang mga pagbabago pag may '
      'internet na.',
  'syncExplain':
      'Sa phone muna naka-save ang tindahan mo, kaya gumagana kahit walang '
      'signal. Pag may internet, kinokopya sa cloud para maibalik mo sa '
      'bagong phone.',
  'signInAgainTitle': 'Mag-sign in ulit para mag-backup',
  'signInAgainMessage':
      'Nag-expire ang sign-in mo sa cloud. Ligtas ang data mo sa phone. '
      'Ilagay ang password para ituloy ang backup.',
  'signInAgain': 'Mag-sign in ulit',
  'signInWrongAccount': 'Ibang account iyan. Gamitin ang email sa itaas.',
  'signInFailed': 'Hindi maka-sign in. Tingnan ang password at internet.',
  'problemsTitle': 'Mga problema',
  'failedRowsHint':
      'Hindi tinanggap ng cloud ang mga ito. Nasa phone pa rin sila at '
      'susubukan ulit.',
  'conflictsTitle': 'Magkaibang bersyon',
  'conflictHint':
      'Magkaiba ang bersyon sa phone at sa cloud. Piliin kung alin ang itatago.',
  'keepPhone': 'Ang nasa phone na ito',
  'keepCloud': 'Ang nasa cloud',
  'onThisPhone': 'Phone na ito',
  'inTheCloud': 'Cloud',
  'conflictResolved': 'Na-save ang pinili mo.',
  'syncSettingsSubtitle': 'Status ng cloud backup',
  'restoreChecking': 'Hinahanap ang naka-save mong tindahan…',
  'restoreOfflineNote':
      'Walang internet, kaya hindi natingnan kung may tindahan ka sa cloud. '
      'Kung nagamit mo na ang TindahanTrack, mag-connect at pindutin ang '
      'Tingnan ulit.',
  'checkAgain': 'Tingnan ulit',
  'restoreDone': 'Naibalik ang tindahan mo mula sa cloud.',

  // Scanner and barcodes
  'scanBarcode': 'I-scan ang barcode',
  'scanItems': 'I-scan ang mga binili',
  'scanShort': 'Scan',
  'scanHint': 'Itutok ang camera sa barcode.',
  'lightOn': 'Buksan ang ilaw',
  'lightOff': 'Patayin ang ilaw',
  'typeCode': 'I-type ang code',
  'useCode': 'Gamitin',
  'cameraDenied':
      'Naka-off ang camera permission. Payagan ito sa settings ng phone para '
      'maka-scan.',
  'cameraFailed': 'Hindi gumana ang camera. Puwede mong i-type ang code.',
  'barcodeLabel': 'Barcode',
  'barcodeHint': 'I-scan o i-type',
  'barcodeHelper': 'Opsyonal. I-scan minsan, tapos i-scan na lang pag nagbenta.',
  'barcodeInvalid': 'Letra at numero lang, hanggang 64, walang space.',
  'barcodeInUse': 'May ibang produkto na gumagamit ng barcode na ito.',

  // Alerts
  'alertLowTitle': 'Paubos na',
  'alertOutTitle': 'Ubos na',
  'notificationsTitle': 'Stock alerts',
  'openAlerts': 'Stock alerts',
  'markAllRead': 'Markahang nabasa lahat',
  'allMarkedRead': 'Nabasa na lahat ng alerts',
  'noAlertsTitle': 'Walang stock alerts',
  'noAlertsMessage': 'May lalabas dito kapag paubos na ang isang produkto.',
  'loadAlertsFailed': 'Hindi ma-load ang stock alerts.',
  'unreadLabel': 'Hindi pa nababasa',
  'permissionTitle': 'Tumanggap ng stock alerts',
  'permissionMessage':
      'Sasabihan ka ng TindahanTrack kapag paubos na ang produkto. '
      'Payagan ang notifications?',
  'permissionDetail':
      'Sa phone ginagawa ang alerts, kaya gumagana kahit walang internet. '
      'Puwede mo itong palitan sa Settings.',
  'allowNotifications': 'Payagan',
  'notNow': 'Hindi muna',
  'settingsNotifications': 'Notifications',
  'lowStockAlerts': 'Alert kapag paubos',
  'lowStockAlertsHint': 'Notification kapag paubos na ang produkto',
  'outOfStockAlerts': 'Alert kapag ubos',
  'outOfStockAlertsHint': 'Notification kapag naubos ang produkto',
  'notificationPermission': 'Phone notifications',
  'permissionAllowed': 'Pinayagan',
  'permissionBlocked': 'Naka-off. Pindutin para buksan ang settings ng phone.',
  'permissionChecking': 'Tinitingnan…',
  'alertsHistoryNote':
      'Phone notifications lang ang mapapatay. Lalabas pa rin ang alerts sa '
      'app.',
  'alertPrefSaveFailed': 'Hindi na-save. Subukan ulit.',

  // Returns
  'returnTitle': 'Ibalik ang ilang item',
  'returnHint':
      'I-type kung ilan ang ibinalik sa bawat isa. Babalik ang stock, at '
      'mase-save ulit ang benta na ang naiwan lang ang laman.',
  'returnHowMany': 'Ilan ang ibinalik',
  'returnRefund': 'Ibabalik sa customer',
  'returnNewTotal': 'Bagong kabuuan ng benta',
  'returnSave': 'I-save ang return',
  'returnChooseItems': 'I-type kung ilan ang ibinalik sa kahit isang item.',
  'returnProductGone':
      'May produkto sa bentang ito na na-delete. Ibalik muna mula sa Basurahan.',
  'returnFailed': 'Hindi na-save ang return. Subukan ulit.',

  // Language
  'languageTitle': 'Wika',
  'languageEnglish': 'English',
  'languageTaglish': 'Taglish',

  // Passwords (Phase 20)
  'passwordNeedsSymbol': "Maglagay ng simbolo, gaya ng @ # ! o \$.",
  'forgotPassword': "Nakalimutan ang password?",
  'resetTitle': "I-reset ang password",
  'resetIntro': "I-type ang email ng account mo. Padadalhan ka namin ng code para gumawa ng bagong password.",
  'sendCode': "Ipadala ang reset email",
  'codeLabel': "Code mula sa email",
  'codeInvalid': "I-type ang code mula sa email (numero lang).",
  'newPasswordLabel': "Bagong password",
  'confirmNewPasswordLabel': "I-type ulit ang bagong password",
  'saveNewPassword': "I-save ang bagong password",
  'resendCode': "Ipadala ulit",
  'changePasswordTitle': "Palitan ang password",
  'changePasswordSubtitle': "Kailangan ng internet",
  'currentPasswordLabel': "Kasalukuyang password",
  'passwordChanged': "Napalitan na ang password. Gamitin ang bago sa susunod na pag-sign in sa kahit anong phone.",
  'signInStaffHint': "Tauhan: huwag i-type dito ang PIN mo. Ang may-ari ang magsa-sign in; saka mo gagamitin ang PIN mo.",

  'resetLinkHow': "Buksan ang email sa PHONE NA ITO at i-tap ang \"Reset password\". Bubukas ang TindahanTrack para makapili ka ng bagong password.",
  'typeCodeInstead': "May numerong code ang email",
  'newPasswordTitle': "Pumili ng bagong password",

  'howMany': 'Ilan?',
  'howManyError': 'Mag-type ng numero mula 1 hanggang 9999.',

  'showFewerSales': 'Ipakita ang mas kaunti',

  'roleOwner': 'May-ari ng tindahan',
  'roleStaff': 'Tauhan',

  'customerOptional': 'Suki (hindi kailangan)',
  'customerOptionalHint': 'I-tap para piliin kung sino ang bumibili',
  'utangChooseCustomerTop': 'Piliin ang suki sa itaas para sa utang.',
  'removeCustomerFromSale': 'Alisin ang suki',
  'paidCashTag': 'Bayad cash',

  'hideReversedSales': 'Itago ang mga na-reverse',

  // Staff (Phase 19)
  'staffTitle': 'Tauhan',
  'staffSettingsSubtitle': 'Mga katulong na may sariling PIN',
  'staffIntro': 'Bubuksan ng tauhan ang app gamit ang sariling PIN. Puwede silang magbenta, mag-scan, tumingin ng stock, mag-utang at tumanggap ng ibinalik na produkto. Hindi nila makikita ang tubo o reports, at hindi sila makakapag-edit ng produkto o presyo. Nakikita kung sino ang nagbenta at nagbalik.',
  'staffNeedsPinTitle': 'Mag-set muna ng sariling PIN',
  'staffNeedsPinMessage': 'Sa PIN screen malalaman ng app kung sino ang gumagamit. I-set muna ang PIN mo, saka magdagdag ng tauhan.',
  'staffEmpty': 'Wala pang tauhan. I-tap ang "Magdagdag ng tauhan" para bigyan ng sariling PIN.',
  'addStaff': 'Magdagdag ng tauhan',
  'staffNameLabel': 'Pangalan',
  'staffPinLabel': 'PIN ng tauhan',
  'staffPinAgainLabel': 'I-type ulit ang PIN',
  'staffPinsDontMatch': 'Hindi magkapareho ang PIN.',
  'staffNameNeeded': 'Maglagay ng pangalan (hanggang 40 letra).',
  'staffNameTaken': 'May tauhan na na ganitong pangalan.',
  'staffPinTaken': 'Gamit na ang PIN na ito. Pumili ng iba.',
  'staffTooMany': 'Hanggang 10 tauhan lang.',
  'staffAdded': 'Naidagdag na. Puwede na silang pumasok gamit ang PIN nila.',
  'removeStaff': 'Alisin',
  'removeStaffTitle': 'Alisin ang tauhan?',
  'staffRemoved': 'Naalis na. Hindi na gumagana ang PIN nila.',
  'staffLock': 'I-lock',
  'staffPinLengthNote': 'Kapag pinalitan mo ang PIN mo ng ibang bilang ng digit, alisin at idagdag ulit ang mga tauhan.',
};

/// Taglish versions of texts that contain numbers or names.
abstract final class TaglishStrings {
  static String moneyError(InputError error) => switch (error) {
    InputError.empty => 'Ilagay ang halaga.',
    InputError.invalid => 'Numero lang, gaya ng 12.50.',
    InputError.tooManyDecimals => 'Hanggang 2 decimal lang.',
    InputError.wholeNumberOnly => 'Numero lang, gaya ng 12.50.',
    InputError.notPositive => 'Dapat higit sa 0.',
    InputError.tooLarge => 'Masyadong malaki ang halaga.',
  };

  static String quantityError(InputError error, ProductUnit unit) =>
      switch (error) {
        InputError.empty => 'Ilagay kung ilan.',
        InputError.invalid => unit.allowsDecimal
            ? 'Numero lang, gaya ng 1.25.'
            : 'Numero lang, gaya ng 24.',
        InputError.tooManyDecimals => 'Hanggang 3 decimal lang.',
        InputError.wholeNumberOnly => 'Buong numero lang para sa ${unit.plural}.',
        InputError.notPositive => 'Dapat higit sa 0.',
        InputError.tooLarge => 'Masyadong marami.',
      };

  static String syncOffline(int pending) =>
      pending == 0 ? 'Offline' : 'Offline: $pending ibaba-backup';

  static String confirmEmailSent(String email) =>
      'Nagpadala kami ng confirmation link sa $email. Buksan ito, tapos '
      'bumalik at mag-sign in.';

  static String authFailureMessage(AuthFailure kind) => switch (kind) {
    AuthFailure.noInternet =>
      'Walang internet. Mag-connect sa Wi-Fi o mobile data at subukan ulit. '
          'Pagkatapos ng setup, gagana na kahit offline.',
    AuthFailure.invalidCredentials => 'Mali ang email o password.',
    AuthFailure.emailInUse =>
      'May account na ang email na ito. Mag-sign in na lang.',
    AuthFailure.weakPassword =>
      'Pumili ng mas matibay na password: hindi bababa sa 8 characters na '
          'may letra at numero.',
    AuthFailure.invalidEmail => 'Maglagay ng tamang email address.',
    AuthFailure.emailNotConfirmed =>
      'I-confirm muna ang email mo. Tingnan ang inbox para sa link.',
    AuthFailure.rateLimited =>
      'Masyadong maraming subok. Maghintay ng isang minuto.',
    AuthFailure.signupDisabled =>
      'Naka-off ang paggawa ng bagong account sa cloud project na ito.',
    AuthFailure.badCode =>
      'Mali o luma na ang code. Magpadala ng bagong code.',
    AuthFailure.samePassword =>
      'Iyan ang kasalukuyang password mo. Pumili ng iba.',
    AuthFailure.unknown => 'May nagkaproblema. Subukan ulit.',
  };

  static String wrongPin(int triesLeft) => triesLeft == 1
      ? 'Mali ang PIN. 1 subok na lang bago maghintay.'
      : 'Mali ang PIN. $triesLeft subok na lang bago maghintay.';

  static String pinWait(int seconds) =>
      'Masyadong maraming maling subok. Subukan ulit pagkalipas ng '
      '$seconds segundo.';

  static String noMatchesTitle(String search) => search.trim().isEmpty
      ? 'Walang produktong tugma sa filters'
      : 'Walang produktong tugma sa "${search.trim()}"';

  static String perUnit(String unit) => 'bawat $unit';
  static String priceFor(String unit) => 'Presyo bawat $unit';
  static String alertWhen(String qty) => 'Alert kapag $qty o mas kaunti';

  static String archiveConfirmMessage(String name, String? stockLeft) =>
      'Ilipat ang $name sa Basurahan? Itatago ito sa listahan at alerts. '
      'Nasa reports pa rin ang dating benta. Puwede mong ibalik mula sa '
      'Produkto > Basurahan.'
      '${stockLeft == null ? '' : ' May $stockLeft pa itong stock.'}';

  static String deleteForeverMessage(String name) =>
      'Burahin nang tuluyan ang $name? Hindi na maibabalik. Lalabas pa rin '
      'ito sa dating benta at reports.';

  static String emptyTrashMessage(int n) =>
      'Burahin nang tuluyan ang ${n == 1 ? 'isang produkto' : 'lahat ng $n '
          'produkto'} sa Basurahan? Hindi na maibabalik. Nasa reports pa rin '
      'ang dating benta.';

  static String movementLabel(MovementType type) => switch (type) {
    MovementType.sale => 'Benta',
    MovementType.restock => 'Restock',
    MovementType.adjustment => 'Adjustment',
    MovementType.saleReversal => 'Binawi',
  };

  static String utangHomeTitle(String total) => 'Utang: $total';
  static String utangSummaryLine(int owing, String collected) =>
      '$owing suki ang may utang · nakolekta ngayon $collected';
  static String utangLimitLine(String limit) => 'Limit $limit';
  static String utangOverLimit(String limit) =>
      'Lalampas ito sa limit niyang $limit. Puwede mo pa ring i-record.';
  static String utangSaleLine(String no) => 'Inutang ($no)';
  static String utangBalanceAfter(String now, String after) =>
      'Utang $now → $after pagkatapos ng bentang ito';
  static String utangConfirmMessage(String name, String total, String after) =>
      '$total na utang ni $name. Magiging $after ang utang niya.';
  static String utangReceiptLine(String name) => 'Utang: $name';
  static String removeCustomerMessage(String name) =>
      'Itatago si $name. Nasa records mo pa rin ang dati niyang benta at bayad.';
  static String addCustomerNamed(String name) =>
      'Idagdag si "$name" bilang suki';
  static String paymentFrom(String name) => 'Bayad ni $name';
  static String utangBalanceNow(String balance) => 'Utang ngayon: $balance';
  static String payAll(String balance) => 'Bayad lahat ($balance)';
  static String paymentTooMuch(String balance) =>
      'Mas malaki iyan sa utang niya ($balance).';
  static String voidPaymentMessage(String amount) =>
      'Kung mali lang ang na-type. Babalik ang $amount sa utang niya. '
      'Nasa kasaysayan pa rin ito, naka-ekis.';
  static String utangReminder(String name, String store, String balance) =>
      'Hi $name! Paalala lang po: ang utang ninyo'
      '${store.isEmpty ? '' : ' sa $store'} ay $balance. Salamat po!';

  static String packSwitchHelper(String units) =>
      'Binibili nang kahon o pakete, binebenta nang $units';
  static String packSizeLabel(String pack, String units) =>
      'Ilang $units sa isang $pack';
  static String packSizeTooSmall(String unit) =>
      'Dapat higit sa 1 $unit ang isang pakete.';
  static String packPriceUneven(String size) =>
      'Hindi pantay ang hati ng presyong ito sa $size. Baguhin nang ilang '
      'sentimo.';
  static String packSummary(String pack, String size, String? price) =>
      '1 $pack = $size${price == null ? '' : ' · $price'}';
  static String packsToAdd(String pack) => 'Ilang $pack ang idadagdag';
  static String packEquals(String pack, String size) => '1 $pack = $size';
  static String packsAddPreview(String pieces, String after) =>
      'Iyan ay $pieces. Magiging $after ang stock.';
  static String costPerPackThisTime(String pack) =>
      'Puhunan bawat $pack ngayon';
  static String packsCount(String pack) => 'Ilang $pack';
  static String pricePerPack(String pack) => 'Presyo bawat $pack';

  static String restockHint(int n, int days) =>
      '$n produkto ang paubos o ubos na. Ang "Bilhin" ay sapat para sa '
      'mga isang linggo, batay sa benta nitong huling $days araw. Baguhin '
      'kung gusto mo, tapos i-share ang listahan.';
  static String restockLeft(String qty) => '$qty na lang';
  static String restockSold(String qty, int days) =>
      'Nabenta $qty sa $days araw';
  static String restockShareTitle(String store, String date) =>
      'Bibilhin${store.isEmpty ? '' : ' - $store'} ($date)';

  static String pricesSaveN(int n) => 'I-save ang $n pagbabago';
  static String pricesConfirmTitle(int n) =>
      'Palitan ang presyo ng $n produkto?';
  static String pricesSaved(int n) => 'Nabago ang presyo ng $n produkto.';
  static String pricesFailed(String? name) => name == null
      ? 'Hindi na-save ang presyo. Ligtas ang data mo; subukan ulit.'
      : 'Tingnan ang presyo ng $name.';
  static String pricesRaiseHint(int n) =>
      'Dagdagan ang presyo ng $n produktong nakikita. Walang mase-save '
      'hangga\'t hindi pinipindot ang I-save.';

  static String countNow(String qty) => 'Ngayon: $qty';
  static String countSaveN(int n) => 'I-save ang $n pagbabago';
  static String countConfirmTitle(int n) =>
      'Baguhin ang stock ng $n produkto?';
  static String countSaved(int n) => 'Nabago ang stock ng $n produkto.';
  static String countFailed(String? name) => name == null
      ? 'Hindi na-save ang bilang. Ligtas ang data mo; subukan ulit.'
      : 'Tingnan ang bilang ng $name.';

  static String linkWhichProduct(String code) =>
      'Anong produkto ito? ($code)';
  static String linkAlready(String name) => 'Naka-link na sa $name.';
  static String linkDone(String name) =>
      'Na-link sa $name. I-scan ang susunod.';
  static String linkSkipped(String code) => 'Nilaktawan ang $code.';

  static String importFound(int products, int categories) =>
      '$products produkto sa $categories kategorya';
  static String importButton(int n) => 'Idagdag ang $n produkto';
  static String importProgress(int done, int total) =>
      'Dinadagdag $done sa $total...';
  static String importAdded(int n) => '$n produkto ang naidagdag';
  static String importCategorized(int n) =>
      '$n na dati nang meron ang nalagyan ng kategorya.';
  static String importSkipped(List<String> names) =>
      'Meron na, hindi ginalaw: ${names.take(5).join(', ')}'
      '${names.length > 5 ? ' at ${names.length - 5} pa' : ''}.';
  static String importProblems(int n) => '$n linya ang nilaktawan:';
  static String importMoreProblems(int n) => '...at $n pa';

  static String streakTitle(int days) => days == 0
      ? 'Wala pang streak'
      : days == 1
      ? '1 araw na sunod-sunod na benta'
      : '$days araw na sunod-sunod na benta';
  static String streakBest(int days) =>
      'Pinakamahaba mo: $days araw na sunod-sunod';

  static String lossWarning(String amount) =>
      'Mas mababa ang presyo sa puhunan. Malulugi ka ng $amount bawat benta.';

  static String productCount(int n) => '$n produkto';
  static String deleteCategoryMessage(String name, int n) => n == 0
      ? 'I-delete ang "$name"?'
      : 'I-delete ang "$name"? Lilipat sa Walang kategorya ang $n produkto '
            'nito.';

  static String salesTodaySummary(int count, String profit) =>
      '$count benta · tubo $profit';
  static String activeProducts(int n) => '$n produkto';
  static String itemCount(int n) => '$n item';

  static String currentStock(String qty) => 'Stock ngayon: $qty';
  static String saleTotal(String amount) => 'Kabuuan: $amount';
  static String newStockWillBe(String qty) => 'Magiging $qty ang stock.';
  static String stockWillBe(String qty) => 'Magiging $qty ang stock.';
  static String onlyInStock(String qty) => '$qty lang ang stock.';
  static String notEnoughStock(String name) =>
      'Kulang ang stock ng $name. Baka may nagbago lang.';
  static String confirmAdd(String qty, String name, String from, String to) =>
      'Magdagdag ng $qty sa $name? Mula $from magiging $to ang stock.';
  static String confirmReduce(
    String qty,
    String name,
    String reason,
    String from,
    String to,
  ) =>
      'Magbawas ng $qty sa $name ($reason)? Mula $from magiging $to ang stock.';
  static String confirmSale(
    String qty,
    String name,
    String total,
    String from,
    String to,
  ) =>
      'Ibenta ang $qty ng $name sa $total? Mula $from magiging $to ang stock.';
  static String stockUpdated(String qty) => 'Nabago ang stock: $qty';
  static String saleRecorded(String no, String total) =>
      'Na-record ang benta $no: $total';

  static String salesSummary(int n) => '$n benta';
  static String onlyLeft(String qty, String name) =>
      '$qty na lang ang $name';
  static String saleConfirmMessage(int items, String total) =>
      '$items item, kabuuan $total.';
  static String saleDone(String no) => 'Na-record ang benta $no';
  static String inStockNow(String qty) => 'Stock: $qty';
  static String stockAfterSale(String now, String after) =>
      'Stock: $now → $after pagkatapos ng benta';
  static String profitEstimate(String amount) => 'Tantiyang tubo $amount';
  static String reversedBanner(String when, String reason) =>
      'Binawi noong $when. Dahilan: $reason. Naibalik ang stock.';
  static String reverseConfirm(String no, int items) =>
      'Bawiin ang benta $no? Ibabalik sa stock ang $items item. Nasa '
      'kasaysayan pa rin ito, naka-markang Binawi.';

  static String reportUtangLine(String amount) =>
      '$amount sa mga bentang ito ay utang';
  static String reportCollectedLine(String amount) =>
      '$amount na utang ang nakolekta sa panahong ito';
  static String salesRevenueCaption(int n) => 'Mula sa $n benta';
  static String marginCaption(int percent) => '$percent% ng benta';
  static String soldQty(String qty) => '$qty ang nabenta';
  static String soldIn(String unitPlural) => 'Binenta nang $unitPlural';
  static String noCostCount(int n) =>
      '$n produkto ang walang puhunan. Pindutin para ayusin.';

  static String syncWaitingShort(int n) => '$n naghihintay';
  static String lastBackedUp(String when) => 'Huling backup: $when';
  static String waitingToBackUp(int n) =>
      'Naghihintay ma-backup: $n pagbabago';
  static String tableKind(String table) => switch (table) {
    'settings' => 'Tindahan',
    'categories' => 'Kategorya',
    'products' => 'Produkto',
    'sales' => 'Benta',
    'stock_movements' => 'Galaw ng stock',
    'notifications' => 'Alert',
    'customers' => 'Suki',
    'customer_payments' => 'Bayad',
    'staff' => 'Tauhan',
    _ => table,
  };

  static String barcodeUsedBy(String name) =>
      'Gamit na ng $name. Gumamit ng ibang barcode.';
  static String scanAdded(String name, String qty, String left, String total) =>
      'Naidagdag ang $name ($qty). $left na lang pagkatapos. Kabuuan $total';
  static String scanNotFound(String code) =>
      'Walang produkto na may barcode $code. I-link muna sa produkto.';
  static String scanArchived(String name) =>
      'Nasa Basurahan ang $name. Ibalik muna para maibenta.';
  static String scanOutOfStock(String name) => 'Ubos na ang $name.';

  static String alertLowMessage(String name, String qty) =>
      'Paubos na ang $name: $qty na lang';
  static String alertOutMessage(String name) => 'Ubos na ang $name';
  static String unreadAlerts(int n) => '$n hindi pa nababasang stock alert';
  static String staffModeBar(String name) =>
      'Tauhan: $name';
  static String soldBy(String name) =>
      'Nagbenta: $name';
  static String staffToday(int count, String total) =>
      count == 0 ? 'Wala pang benta ngayon' : '$count benta ngayon · $total';
  static String staffPinHint(int digits) =>
      '$digits digit, kasinghaba ng PIN mo';
  static String removeStaffMessage(String name) =>
      'Hindi na makakapasok si $name. Mananatili ang mga dati niyang benta.';
  static String scanNotLinkedStaff(String code) =>
      'Hindi pa naka-link ang barcode $code. Hanapin ang produkto sa pangalan at sabihan ang may-ari na i-link ito.';
  static String resetCodeSent(String email) =>
      'Nagpadala kami ng code sa $email. Puwedeng tumagal ng isang minuto. Tingnan din ang Spam.';
  static String resetLinkSent(String email) =>
      'Nagpadala kami ng email sa $email. Puwedeng tumagal ng isang minuto. Tingnan din ang Spam.';
  static String newPasswordFor(String email) =>
      'Mag-type ng bagong password para sa $email.';
  static String howManyLabel(String current) => 'Ngayon: $current';
  static String scanRemoved(String name) => 'Tinanggal ang $name sa benta.';
  static String seeAllSales(int n) => 'Tingnan lahat ng $n benta';
  static String grossProfitLine(String profit) => 'tubo $profit';
  static String customerReceiptLine(String name) => 'Suki: $name';
  static String utangFor(String name) => 'Utang ni $name.';
  static String cashSaleLine(String no) => 'Binili, bayad cash ($no)';
}
