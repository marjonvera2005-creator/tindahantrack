# TindahanTrack: Phase 1 Plan

Offline-first inventory and sales app for one sari-sari store owner. Android only, Philippine Peso.

Status: **Draft, waiting for owner approval.** No code is written until this plan is approved.

Contents

1. Key decisions in plain English
2. System architecture
3. Folder structure
4. Design system
5. Screen-by-screen UI/UX specifications
6. Business rules (stock, money, alerts)
7. SQLite schema
8. Supabase PostgreSQL schema and RLS
9. Entity relationships
10. Synchronization strategy
11. Packages and Android permissions
12. Prioritized development checklist (Phases 2 to 12)
13. Open decisions that need your answer

---

## 1. Key decisions in plain English

| Topic | Decision | Why |
|---|---|---|
| Where data lives | The phone (SQLite) is always the main copy. Supabase is the backup and sync copy. | The store must keep working with no signal. |
| Saving | Every change is saved on the phone first and marked "pending". A sync service uploads pending rows later. | A failed upload never blocks a sale or a restock. |
| Money | Stored as whole centavos (`₱12.50` = `1250`). Never stored as decimals. | Avoids rounding errors like `0.1 + 0.2 = 0.30000000000000004`. |
| Quantities | Stored as whole "milli-units" (`1.25 kg` = `1250`, `24 pcs` = `24000`). | Lets kilograms have decimals without floating-point drift, and keeps one rule for every unit. |
| Stock changes | Stock is never typed in directly after a product is created. It only changes through Add Stock, Reduce Stock, Record Sale or Reverse Sale, and each one writes a stock movement. | Every peso and every piece can be traced. |
| Deleting | Nothing with history is deleted. Products are archived. Sales are reversed, not removed. | Past reports stay correct. |
| IDs | Every row gets a UUID made on the phone. | The same sale can be uploaded twice and the cloud keeps only one copy. |
| Profit | Each sale line saves the purchase cost at the moment of sale. | Changing a cost later does not rewrite old profit. |
| Alerts | Local Android notifications, decided on the phone. | Works with no internet. |

---

## 2. System architecture

### 2.1 Layers

```
┌─────────────────────────────────────────────────────────────┐
│ PRESENTATION   features/*/screens, features/*/widgets       │
│                Reads state from Providers. Never touches DB.│
├─────────────────────────────────────────────────────────────┤
│ STATE          providers/ (ChangeNotifier + Provider)       │
│                Loading / data / empty / error per screen.   │
├─────────────────────────────────────────────────────────────┤
│ SERVICES       services/                                    │
│                StockAlertService, LocalNotificationService, │
│                SyncService, ConnectivityService,            │
│                AuthService, BackupService, PinService       │
├─────────────────────────────────────────────────────────────┤
│ REPOSITORIES   repositories/                                │
│                Business operations + SQLite transactions.   │
│                Mark rows pending, emit change events.       │
├─────────────────────────────────────────────────────────────┤
│ DATA SOURCES   core/database (SQLite DAOs)                  │
│                core/supabase (remote data source, RPCs)     │
└─────────────────────────────────────────────────────────────┘
```

Rules

- Screens call providers. Providers call repositories or services. Only repositories and `SyncService` touch SQLite. Only `SyncService` and `AuthService` touch Supabase.
- Repositories **only write locally**. They never wait for the cloud.
- After any write, a repository emits a change event on `LocalChangeBus` (a broadcast stream keyed by table name). Providers listening to that table reload. This is how the Dashboard updates right after a sale on another tab.
- After any write, the repository calls `SyncService.schedule()`, which waits 10 seconds for more changes before trying to upload.

### 2.2 Main runtime flows

**Record a sale (offline or online, same path)**

```
RecordSaleScreen -> RecordSaleProvider.confirm()
  -> SalesRepository.createSale(draft)          // one SQLite transaction:
       insert sales row                          //   status=completed, sync_status=pending
       insert sale_items (price + cost snapshot)
       for each line: re-read product, check stock, update stock, version+1
       insert stock_movements (type=SALE)
     commit  (any failure rolls back everything)
  -> StockAlertService.evaluate(productIds)      // may show a local notification
  -> LocalChangeBus.emit(sales, products, stock_movements)
  -> SyncService.schedule()                      // uploads later if possible
```

**App start**

```
main() -> open SQLite (create or migrate) -> init notifications
       -> restore Supabase session from storage (works offline)
       -> route: no account -> onboarding | PIN set -> PIN lock | else -> Home
       -> StockAlertService.evaluateAll()        // catches anything missed
       -> SyncService.trySync()                  // silent, non-blocking
```

### 2.3 Dependency wiring

One plain `AppServices` object is built in `main.dart` (database, DAOs, repositories, services) and given to the widget tree with `Provider<AppServices>.value`. Feature providers are created per screen with `ChangeNotifierProvider(create: ...)` and read what they need from `AppServices`. `ConnectivityProvider`, `SyncStatusProvider`, `AuthProvider` and `SettingsProvider` live at the app root because many screens show them.

---

## 3. Folder structure

```
lib/
  main.dart                         App entry, builds AppServices, root providers
  app.dart                          MaterialApp, theme, router, PIN lock gate

  core/
    constants/
      app_constants.dart            Units, limits, sync timings
      app_strings.dart              All visible text in one place (ready for Filipino later)
    theme/
      app_colors.dart               Primitive + semantic color tokens
      app_typography.dart           Text styles, tabular figures
      app_spacing.dart              Spacing, radius, sizes
      app_theme.dart                ThemeData (Material 3, light)
    database/
      app_database.dart             Open, PRAGMAs, migrations, transaction helper
      migrations/
        migration_v1.dart           CREATE TABLE / INDEX statements
      daos/
        profile_dao.dart
        settings_dao.dart
        category_dao.dart
        product_dao.dart
        sale_dao.dart
        sale_item_dao.dart
        stock_movement_dao.dart
        notification_dao.dart
        alert_state_dao.dart
        sync_meta_dao.dart
    supabase/
      supabase_config.dart          URL + publishable (anon) key via --dart-define
      remote_data_source.dart       Calls push_* RPCs and pull queries
    utils/
      money.dart                    Parse/format centavos, no doubles
      quantity.dart                 Parse/format milli-units per unit
      stock_state.dart              AVAILABLE / LOW / OUT rule
      date_utils.dart               Manila day/week/month ranges
      uuid_gen.dart
      result.dart                   Success/Failure wrapper for repository calls
    widgets/
      app_button.dart
      stock_badge.dart
      money_text.dart
      quantity_input.dart
      money_input.dart
      stat_tile.dart
      sync_status_chip.dart
      empty_state.dart
      error_state.dart
      skeleton_block.dart
      confirm_sheet.dart
      section_header.dart
    events/
      local_change_bus.dart

  models/
    profile.dart  store_settings.dart  category.dart  product.dart
    sale.dart  sale_item.dart  stock_movement.dart  app_notification.dart
    enums.dart                      Unit, MovementType, SaleStatus, StockState, SyncStatus
    report_models.dart              SalesSummary, BestSeller, InventoryValuation

  repositories/
    auth_repository.dart
    settings_repository.dart
    category_repository.dart
    product_repository.dart
    inventory_repository.dart       addStock, reduceStock (transactions)
    sales_repository.dart           createSale, reverseSale (transactions)
    notification_repository.dart
    report_repository.dart          Read-only SQL aggregates

  services/
    connectivity_service.dart       connectivity_plus + real reachability probe
    sync_service.dart               Push, pull, retry, backoff, conflicts
    stock_alert_service.dart        State transitions, de-duplication
    local_notification_service.dart flutter_local_notifications wrapper
    backup_service.dart             VACUUM INTO, validate, restore
    pin_service.dart                Salted hash in secure storage
    auth_service.dart               Supabase Auth

  providers/
    auth_provider.dart  connectivity_provider.dart  sync_status_provider.dart
    settings_provider.dart

  features/
    authentication/   screens: welcome, sign_in, create_account, store_setup, pin_setup, pin_lock, preparing
    dashboard/        screens: dashboard  | providers: dashboard_provider
    products/         screens: product_list, product_detail, product_form, categories
                      providers: product_list_provider, product_form_provider
    inventory/        widgets: add_stock_sheet, reduce_stock_sheet | providers: stock_adjust_provider
    sales/            screens: sales_history, record_sale, sale_detail
                      providers: sales_history_provider, record_sale_provider
    notifications/    screens: notification_list | providers: notification_list_provider
    reports/          screens: reports | widgets: sales_bar_chart, best_sellers_list
                      providers: reports_provider
    settings/         screens: settings, sync_backup, archived_products, notification_prefs, security
                      providers: sync_backup_provider
```

The prompt's suggested `providers/` folder holds only the app-wide providers. Screen-level providers live inside each feature so each feature stays self-contained.

---

## 4. Design system

### 4.1 Tokens (primitive -> semantic)

**Primitive colors**

| Token | Hex | Notes |
|---|---|---|
| `mustard500` | `#D6A928` | Brand mustard |
| `mustard100` | `#F6EBC7` | Tint for selected states |
| `green700` | `#194D35` | Brand dark green |
| `green900` | `#0F3324` | Text on mustard |
| `green50` | `#E8F0EB` | Tint |
| `warmWhite` | `#FAF8F0` | App background |
| `surface` | `#FFFFFF` | Cards, sheets (a near-white `#FFFEFA` if pure white looks harsh on device) |
| `ink900` | `#1F2A24` | Primary text (green-tinted near-black) |
| `ink600` | `#55625A` | Secondary text |
| `line200` | `#E4E0D2` | Dividers, input borders |
| `red600` | `#B3261E` / tint `#FBE9E7` | Out of stock, errors |
| `orange600` | `#B45309` / tint `#FDEEDC` | Low stock |
| `okGreen600` | `#2E7D4F` / tint `#E5F3EA` | Available, success |

**Semantic roles**

| Role | Value | Rule |
|---|---|---|
| `bgApp` | warmWhite | Every screen background |
| `bgHeader`, `bgNavBar` | green700 | App bars and bottom navigation |
| `onHeader` | white | Titles and icons on green |
| `actionPrimary` | mustard500 fill | The one main action on a screen |
| `onActionPrimary` | green900 | Label on mustard buttons |
| `actionSecondary` | green700 outline + text | Second action |
| `danger` | red600 | Destructive buttons, out-of-stock |
| `warning` | orange600 | Low stock |
| `success` | okGreen600 | Available, "saved" feedback |

**Contrast checks (WCAG AA)**

| Pair | Ratio | Result |
|---|---|---|
| white on green700 | ~9.7:1 | Pass |
| green700 on warmWhite | ~9.2:1 | Pass |
| green900 on mustard500 | ~6.3:1 | Pass |
| green700 on mustard500 | ~4.4:1 | Fails for small text, so labels on mustard use green900 |
| white on mustard500 | ~2.1:1 | Fails, never used |
| mustard500 text on warmWhite | ~2.0:1 | Fails, so **mustard is never used for text**, only fills and indicators |
| `#2E7D4F` on its tint `#E5F3EA` | ~4.4:1 | Fails for small text, so badge text uses `#23633E` (~6.2:1) |
| `#B45309` on its tint `#FDEEDC` | ~4.5:1 | Borderline, so badge text uses `#9A4508` (~5.8:1) |
| `#B3261E` on its tint `#FBE9E7` | ~5.6:1 | Pass |

Status icons keep the brighter 600 colors; status text uses the darker 700 colors.

**Amber vs mustard conflict.** The brand mustard and a standard amber warning look almost the same. Low stock uses a deeper **orange** (`#B45309`) with an icon and the words "Low stock", so it never looks like a button. Stock status is always shown with color + icon + label, never color alone.

### 4.2 Typography

- Font: **Figtree**, bundled as an asset (no runtime download, so it works offline). Readable at small sizes, supports `ñ` and the `₱` sign.
- All money and quantity text uses `FontFeature.tabularFigures()` so digits line up in lists.
- Text must still lay out at 130% system font size.

| Style | Size / line height | Weight | Use |
|---|---|---|---|
| `display` | 32 / 38 | 700 | Today's sales amount |
| `title` | 22 / 28 | 700 | Screen titles |
| `heading` | 18 / 24 | 600 | Section headers, sheet titles |
| `body` | 16 / 24 | 400 | Default text |
| `bodyStrong` | 16 / 24 | 600 | Product names, amounts in lists |
| `label` | 14 / 20 | 600 | Buttons, chips, badges |
| `caption` | 13 / 18 | 400 | Timestamps, helper text (smallest allowed) |

### 4.3 Spacing, shape, size

- Spacing scale: 4, 8, 12, 16, 20, 24, 32. Screen side padding 16. Gap between sections 24.
- **Radius lock:** buttons and inputs 12, cards and tiles 16, bottom sheets 24 (top corners), chips and badges fully rounded. No other radii.
- Touch targets at least 48 dp. Primary buttons 56 dp tall, full width in sheets.
- Elevation: cards are flat white on warm white with a 1 dp `line200` border. Only bottom sheets and dialogs cast a shadow (soft, green-tinted).

### 4.4 Icons and motion

- Icons: Flutter's built-in Material icons, outlined style, size 24 (20 inside chips). All icons are named in `lib/core/theme/app_icons.dart`. (Phosphor was planned but does not compile on Flutter 3.44.)
- Motion: Material default page transitions only. Bottom sheets slide up. A short (150 ms) color change confirms a tap. No looping animations, no shimmer. Loading placeholders are plain grey blocks shaped like the final content, shown only if loading takes longer than 150 ms.

### 4.5 Core components

| Component | Spec |
|---|---|
| `AppButton.primary` | Mustard fill, green900 label, 56 dp, radius 12. Pressed: 4% darker + scale 0.98. Disabled: `line200` fill, `ink600` label. Shows a small inline progress indicator and stays disabled while saving (prevents double taps). |
| `AppButton.secondary` | Transparent, 1.5 dp green700 border, green700 label. |
| `AppButton.danger` | red600 fill, white label. Only inside confirmations. |
| `StockBadge` | Pill: icon + text. Available (check icon, green tint), Low stock (warning icon, orange tint), Out of stock (x-circle icon, red tint). |
| `MoneyText` | Formats centavos as `₱1,234.50` with `intl` `en_PH`. Tabular figures. |
| `QuantityInput` | Large numeric field with minus and plus buttons on each side. Number keyboard. Decimal key only for kg and g. Shows the unit inside the field. Error text below. |
| `MoneyInput` | `₱` prefix, number keyboard with decimal, max 2 decimals, parsed as a string into centavos. |
| `StatTile` | White tile, icon, big number, label below, tappable to a filtered list. |
| `SyncStatusChip` | In the Home app bar. States: "Backed up 2:14 PM" (cloud-check), "Offline: 12 to back up" (cloud-slash), "Backing up..." (arrows), "Sync problem" (warning, tap opens Sync & Backup). |
| `ConfirmSheet` | Bottom sheet that restates the action in a full sentence with before and after numbers, plus Cancel and the action button. |
| `EmptyState` | Icon, one-line title, one-line hint, one action button. |
| `ErrorState` | Icon, plain message, "Try again" button. Technical details hidden behind "Show details". |

### 4.6 Copy rules

- Plain, short English. Verbs on buttons: "Add stock", "Save product", "Record sale", "Reverse sale".
- Confirmations always say what will happen in numbers: "Add 24 pcs to Coke Mismo 290ml? Stock goes from 6 to 30."
- Dates: `Nov 25, 2026 · 2:14 PM`. Today and yesterday are shown as "Today" and "Yesterday".
- All strings live in `app_strings.dart` so a Filipino version can be added later without touching screens.

---

## 5. Screen-by-screen UI/UX specifications

Every data screen handles four states: **loading** (grey skeleton blocks), **empty** (`EmptyState` with the next step), **error** (`ErrorState` with "Try again"), and **success** (data, plus a green snackbar after saving).

### 5.0 Navigation map

```
First launch:
Welcome -> Sign in / Create account -> Store info -> App PIN (optional) -> Preparing -> Home

Bottom navigation (dark green bar, mustard indicator on the selected tab, labels always visible):
[Home]  [Products]  [Sales]  [Reports]  [Settings]

Home      -> Notifications, Product detail, Sale detail, filtered Products
Products  -> Product detail -> Edit product / Add stock / Reduce stock / Archive
          -> Add product, Categories
Sales     -> Record sale -> Confirm ; Sale detail -> Reverse sale
Reports   -> (single scrolling screen)
Settings  -> Store info, Security (PIN), Notifications, Sync & Backup, Archived products, Account
```

### 5.1 Onboarding and lock

**S01 Welcome**
- Layout: dark green top half with the app name "TindahanTrack" and a short line "Track your stock and sales, even without signal." Warm white bottom half with a primary button "Get started" and a text button "I already have an account".
- No data states.

**S02 Create account / Sign in**
- Fields (label above, error below): Email, Password (show/hide toggle), Confirm password (create only).
- Needs internet **one time**. If offline, show an inline banner: "Connect to the internet to set up your account. After this, the app works offline."
- Errors: wrong password, email already used, weak password (min 8 chars), no connection. Each shown under the field or as the banner, never as a code.
- Success -> S03 (create) or Preparing (sign in, then a cloud restore runs if data exists).

**S03 Store information**
- Field: Store name (required, 1 to 60 chars). Helper: "Shown on your dashboard and reports."
- Button: "Continue".

**S04 App PIN (optional)**
- Title: "Lock the app with a PIN?" Two buttons: "Set a PIN" and "Skip for now".
- Set flow: enter 4 to 6 digits on a large number pad, then re-enter. Mismatch shows "PINs don't match. Try again."
- Helper: "You can change this anytime in Settings."

**S05 Preparing**
- Creates the local database, saves profile and settings, asks for notification permission with an explanation first: "TindahanTrack can warn you when a product is running low. Allow notifications?" Then the Android system prompt (Android 13+).
- Progress shown as a checklist: Setting up your store, Restoring your data (if any), Done.
- Error: if restore fails, "Your account is ready but we couldn't download your data. You can try again in Settings > Sync & Backup." Continue still allowed.

**S06 PIN lock**
- Shown on app start and after 2 minutes in the background, only if a PIN is set.
- Number pad, 5 wrong tries -> 30 second wait. "Forgot PIN?" -> sign in with email and password (needs internet) to reset.

### 5.2 Home / Dashboard

Purpose: see today at a glance and jump to the three most common actions.

Layout (top to bottom)
1. **App bar** (green): store name (left), `SyncStatusChip`, bell icon with unread count badge.
2. **Today's sales tile** (full width, white): label "Today's sales", `display` amount `₱3,482.75`, caption "27 sales · gross profit ₱612.40".
3. **Stock tiles** (2 columns): "Low stock" with count and orange icon, "Out of stock" with count and red icon. Tapping opens Products filtered to that state.
4. **Active products row** (slim, full width): "142 active products" -> Products.
5. **Quick actions** (3 large buttons in a row, icon above label): Add product, Add stock, Reduce stock. Add stock and Reduce stock open a product picker sheet first, then the stock sheet.
6. **Recent sales** (section header with "See all"): last 5 sales as rows: transaction no., time, item count, total. Reversed sales show a grey "Reversed" tag.
7. **Recent stock activity** ("See all"): last 5 movements: product, type tag (Sale / Restock / Adjustment / Reversal), signed quantity (`+24 pcs`, `-2 pcs`), time.

States
- Loading: grey blocks shaped like the tiles and five list rows.
- Empty (no products yet): replaces sections 3 to 7 with "Add your first product to start tracking stock." + "Add product" button.
- No sales today: the tile shows `₱0.00` and "No sales yet today".
- Error: `ErrorState` for the section that failed. Other sections still show.

### 5.3 Products

**P01 Product list**
- App bar: "Products", search icon (expands into a search field, matches name, ignores case, updates as you type with a 250 ms delay), overflow menu: Categories, Archived products.
- Under the app bar:
  - Stock filter (segmented, one choice): All, Low, Out, Available. This is the **Stock Monitoring** view.
  - Category chips (horizontal scroll): All, then each category, then Uncategorized.
- List rows (72 dp): product name (`bodyStrong`), category + unit (caption), selling price on the right, stock quantity with unit under it, `StockBadge`.
- Sort: Out of stock first, then Low, then name A to Z. A sort menu offers Name and Stock (lowest first).
- FAB (mustard, green900 icon): "Add product".
- States: loading skeleton rows. Empty catalog: "No products yet" + "Add product". Empty search/filter: "No products match 'cok'." + "Clear filters". Error: `ErrorState`.

**P02 Product detail**
- Header: optional photo (square, 96 dp, placeholder icon if none), name, category, `StockBadge`.
- Stock block: big quantity "30 pcs", caption "Alert when 6 pcs or less".
- Action row: "Add stock" (primary), "Reduce stock" (secondary).
- Info list: Selling price, Purchase cost, Profit per unit (and margin %), Unit, Last updated.
- Stock history: last 20 movements with type, signed quantity, before -> after, reason, date. "Show more" loads more.
- App bar actions: Edit, overflow: Archive.
- Archive confirmation: "Archive Coke Mismo 290ml? It will be hidden from your lists and alerts. Past sales stay in your reports. You can restore it from Settings." If stock > 0, add: "It still has 30 pcs in stock."

**P03 Add / Edit product**
- Fields (label above, helper or error below):
  - Photo (optional): tap to take a photo or choose from gallery.
  - Product name (required, 1 to 80 chars). Warning (not a block) if an active product has the same name.
  - Category (dropdown, optional, includes "+ New category").
  - Unit (required): pcs, pack, bottle, box, sachet, kg, g.
  - Selling price (required, more than ₱0.00). Helper for kg/g: "Price per kg" or "Price per g".
  - Purchase cost (optional, default ₱0.00). Helper: "What you pay the supplier per unit. Used to estimate profit." Warning if lower selling price than cost: "You'll lose ₱1.50 on each sale." (allowed).
  - Starting stock (**Add only**, default 0). Hidden on Edit; stock is changed only through Add stock / Reduce stock.
  - Alert me at (minimum stock, default 0, same decimal rules as the unit). Helper: "You'll be notified when stock is this low or lower."
- Button: "Save product" (sticky at the bottom).
- Leaving with unsaved changes asks "Discard changes?".
- Save: validate -> save locally (and an ADJUSTMENT movement "Opening stock" if starting stock > 0) -> snackbar "Product saved" -> back to detail.

**P04 Categories**
- List of categories with product counts. Add (dialog with one field), Rename, Delete.
- Delete confirmation: "Delete 'Drinks'? Its 12 products will move to Uncategorized." Soft delete.
- Empty: "No categories yet. Categories help you filter products." + "Add category".

### 5.4 Inventory sheets

**I01 Add stock (bottom sheet)**
- Title: product name, caption "Current stock: 6 pcs".
- `QuantityInput` "Quantity to add" (required, more than 0).
- Optional "Cost per unit this time" prefilled with the current purchase cost. If changed, a checkbox "Update the product's purchase cost" (checked by default).
- Optional "Note" (e.g., supplier name), 0 to 120 chars.
- Live preview line: "New stock will be 30 pcs."
- Button "Add stock" -> `ConfirmSheet`: "Add 24 pcs to Coke Mismo 290ml? Stock goes from 6 to 30." -> save -> snackbar "Stock updated: 30 pcs".

**I02 Reduce stock (bottom sheet)**
- Title + current stock.
- Reason (required, chips): **Sold to customer**, Damaged or expired, Used by household, Count correction.
- `QuantityInput` "Quantity to remove". Error if more than current stock: "Only 6 pcs in stock."
- If "Sold to customer": shows "Price per unit" prefilled with the selling price (editable) and the line total. This creates a real one-item sale so it appears in sales and reports.
- Otherwise: optional note; saved as an ADJUSTMENT.
- Live preview: "Stock will be 4 pcs." When this crosses the alert level, an orange line: "This will be low stock."
- Confirm sheet restates the change, then save.

**I03 Product picker sheet** (used by Home quick actions and Record sale)
- Search field focused automatically, recent products first, then results. Rows show name, stock and badge. Out-of-stock products are shown but disabled in sale mode.

### 5.5 Sales

**SL01 Sales history**
- App bar: "Sales", date range button (Today, Yesterday, Last 7 days, This month, Custom).
- Summary strip: total sales amount and number of sales for the range (reversed sales excluded).
- List grouped by day with a day header and day total. Row: transaction no. `251125-007`, time, "3 items", total, "Reversed" tag if reversed.
- FAB (mustard): "Record sale".
- Empty: "No sales in this period." + "Record sale". Loading and error as standard.

**SL02 Record sale**
- Lines list. Each line: product name, `QuantityInput` (small), price per unit (editable, prefilled), line subtotal, remove icon. The same product added twice merges into one line.
- "Add product" button opens the picker sheet (I03). Empty state inside the screen: "Add the products the customer bought."
- Bottom panel (sticky): Total `₱87.00`; optional "Cash received" `MoneyInput`; "Change ₱13.00" shown when cash is entered. Error if cash is less than total: "Cash received is less than the total."
- Validation before confirm: at least one line, each quantity more than 0 and not more than current stock ("Only 4 pcs of Lucky Me Pancit Canton left").
- Button "Record sale" -> confirm sheet listing items and total -> save in one transaction -> success screen with "Sale 251125-007 recorded", buttons "New sale" and "Done".
- The sale ID is created when the screen opens, so a double tap cannot save the sale twice.

**SL03 Sale detail**
- Receipt-style layout: store name, transaction no., date and time, status.
- Items: name (snapshot), quantity x unit price, subtotal.
- Totals: total, cash received, change. Caption: "Estimated gross profit ₱18.40".
- If reversed: red banner "Reversed on Nov 25, 2026 · 3:02 PM. Reason: Customer returned items. Stock was returned."
- Button (completed only): "Reverse sale" (danger, secondary style).

**SL04 Reverse sale confirmation**
- Text: "Reverse sale 251125-007? The 3 items will be added back to stock. The sale stays in your history marked as Reversed."
- Required reason chips: Wrong entry, Customer returned, Other (with note).
- Confirm -> one transaction -> snackbar "Sale reversed. Stock returned."

### 5.6 Reports

Single scrolling screen.

1. **Period switch** (segmented): Daily, Weekly, Monthly. Arrows to move to the previous or next period. Label: "Today", "Nov 24 to Nov 30", "November 2026".
2. **Revenue and profit tiles** (side by side):
   - "Sales revenue" ₱ amount, caption "Money from completed sales".
   - "Estimated gross profit" ₱ amount and margin %, caption "Revenue minus product cost".
   - An info icon opens: "Gross profit uses the purchase cost saved on each product when it was sold. If you didn't update a product's cost when your supplier changed prices, this number will be off. It doesn't include rent, electricity or other expenses."
3. **Bar chart** (fl_chart): Daily = sales per hour today; Weekly = per day of the week (Mon to Sun); Monthly = per day of the month. Bars in green700, the selected bar in mustard. Tap a bar to see its value. Zero-sales periods show a flat chart with "No sales in this period".
4. **Best-selling products**: top 10 by revenue for the period. Each row: rank, name, quantity sold with unit, revenue. A toggle switches ranking to "By quantity" (grouped per unit, since pcs and kg can't be added together).
5. **Inventory value** (current, not period-based): "At cost" (stock x purchase cost) and "At selling price" (stock x selling price), plus "Products with no cost set: 4" with a link to fix them.

Loading: skeleton tiles and chart block. Error: `ErrorState`.

### 5.7 Notifications

**N01 Notification list** (from the bell on Home)
- Rows: icon (orange for low, red for out), message "Coke Mismo 290ml is low: 5 pcs left", time, unread dot only for unread rows. Tap marks read and opens the product.
- "Mark all as read" in the app bar.
- Empty: "No stock alerts. You'll see a message here when a product is running low."

### 5.8 Settings

Grouped list:

- **Store**: Store name (edit dialog).
- **Security**: App PIN (Set / Change / Remove), Lock after (Immediately, 2 min, 10 min).
- **Notifications**: Low stock alerts on/off, Out of stock alerts on/off, "Check notification permission" (opens system settings if denied). Turning alerts off stops phone notifications only; the in-app history still records them.
- **Sync & Backup** (screen):
  - Status card: connection (Online / Offline), "Last backed up: Today, 2:14 PM", "Waiting to back up: 12 changes".
  - "Sync now" button (disabled offline, with "No internet right now").
  - Problems list (only if any): failed rows with plain reasons, and conflicts with "Keep this phone's version" / "Keep cloud version".
  - "Save a backup file": creates a copy of the database and opens the share/save screen.
  - "Restore from backup file": warning dialog "This will replace all data on this phone with the backup. A safety copy of your current data will be saved first." -> pick file -> validate -> restore -> restart data.
  - "Restore from cloud": downloads all your cloud data onto this phone (used on a new phone).
- **Products**: Archived products (list with "Restore").
- **Account**: email, "Sign out". If unsynced changes exist: "12 changes aren't backed up yet. Signing out will keep them on this phone until you sign in again with the same account."
- **About**: app version, currency "Philippine Peso (₱)".

---

## 6. Business rules

### 6.1 Stock state

```
if stock == 0                         -> OUT        (Out of stock, red)
else if stock <= min_stock            -> LOW        (Low stock, orange)
else                                  -> AVAILABLE  (green)
```

- Stock can never go below zero. Enforced three ways: UI validation, a re-check inside the transaction, and a `CHECK (stock_qty_milli >= 0)` constraint.
- If `min_stock` is 0, a product is never LOW; it goes straight from AVAILABLE to OUT.
- Archived products have no state and are excluded from counts and alerts.

### 6.2 Alert de-duplication

A local table `product_alert_state` remembers the last state per product.

| From -> To | Notify? |
|---|---|
| AVAILABLE -> LOW | Yes: "low stock" |
| AVAILABLE -> OUT | Yes: "out of stock" |
| LOW -> OUT | Yes: "out of stock" |
| LOW -> LOW (more sold) | No |
| OUT -> LOW (partial restock) | No (getting better) |
| any -> AVAILABLE | No, but the state resets so a future drop alerts again |

- Evaluated after every product change and on app open. (Phase 7: every active product is checked each time; a store has hundreds of products at most, so this is fast and also covers min-stock edits.)
- A product seen for the first time (new product, or the first open after installing Phase 7) only has its state saved, with no alert.
- Also re-evaluated when the minimum stock level is edited.
- Each alert is saved in `notifications` (synced). The Android notification uses an ID derived from the product so a newer alert replaces the older one in the tray.
- Notification preferences control only the Android pop-up, not the in-app history.

### 6.3 Money

- `Money.parsePesos("12.5")` -> `1250`. Parsing is string-based (split on `.`), at most 2 decimals, no `double`.
- Line subtotal = `round_half_up(unit_price_centavos * quantity_milli / 1000)`, computed with integers.
- Sale total = sum of line subtotals. Change = cash received - total (only when cash is entered, must be >= 0).
- Display: `NumberFormat.currency(locale: 'en_PH', symbol: '₱', decimalDigits: 2)`.

### 6.4 Quantities and units

| Unit | Label | Decimals allowed | Example stored value |
|---|---|---|---|
| pc | pcs | No | 24 pcs -> 24000 |
| pack | packs | No | |
| bottle | bottles | No | |
| box | boxes | No | |
| sachet | sachets | No | |
| kg | kg | Up to 3 | 1.25 kg -> 1250 |
| g | g | Up to 3 | 250 g -> 250000 |

Whole-number units are enforced in the database: `CHECK (unit IN ('kg','g') OR stock_qty_milli % 1000 = 0)`. Display trims trailing zeros (`1.250 kg` -> `1.25 kg`).

### 6.5 Transaction numbers

- Format `YYMMDD-NNN` (e.g., `251125-007`), counter resets daily, stored in `app_meta`.
- After a restore, the counter is set from the highest existing number for that day.
- The UUID is the real identity used for sync. The transaction number is for people to read.

### 6.6 Time

- Stored as UTC epoch milliseconds in SQLite and `timestamptz` in Postgres.
- "Today", "this week" (Monday to Sunday) and "this month" use the phone's local time (Asia/Manila).

### 6.7 Profit and its limits

- `gross_profit = Σ(subtotal) - Σ(round(unit_cost_centavos * quantity_milli / 1000))` over completed sales.
- The cost is the product's purchase cost **at the moment of sale** (saved on `sale_items.unit_cost_centavos`). It is not FIFO or weighted average.
- Limits shown to the owner: products with no cost set show 100% margin; costs that weren't updated after a supplier price change make profit wrong; operating expenses are not included.

---

## 7. SQLite schema (local, `PRAGMA user_version = 1`)

Connection setup: `PRAGMA foreign_keys = ON; PRAGMA journal_mode = WAL;`

Common sync columns on synced tables: `version INTEGER NOT NULL DEFAULT 1`, `sync_status TEXT NOT NULL DEFAULT 'pending' CHECK (sync_status IN ('pending','synced','failed'))`, `sync_error TEXT`.

```sql
CREATE TABLE profiles (
  id            TEXT PRIMARY KEY,            -- Supabase auth user id
  email         TEXT NOT NULL,
  created_at    INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL
);

CREATE TABLE settings (
  owner_id              TEXT PRIMARY KEY REFERENCES profiles(id),
  store_name            TEXT NOT NULL CHECK (length(trim(store_name)) BETWEEN 1 AND 60),
  currency_code         TEXT NOT NULL DEFAULT 'PHP',
  notify_low_stock      INTEGER NOT NULL DEFAULT 1 CHECK (notify_low_stock IN (0,1)),
  notify_out_of_stock   INTEGER NOT NULL DEFAULT 1 CHECK (notify_out_of_stock IN (0,1)),
  created_at            INTEGER NOT NULL,
  updated_at            INTEGER NOT NULL,
  version               INTEGER NOT NULL DEFAULT 1,
  sync_status           TEXT NOT NULL DEFAULT 'pending',
  sync_error            TEXT
);

CREATE TABLE categories (
  id           TEXT PRIMARY KEY,
  owner_id     TEXT NOT NULL REFERENCES profiles(id),
  name         TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 40),
  created_at   INTEGER NOT NULL,
  updated_at   INTEGER NOT NULL,
  deleted_at   INTEGER,
  version      INTEGER NOT NULL DEFAULT 1,
  sync_status  TEXT NOT NULL DEFAULT 'pending',
  sync_error   TEXT
);
CREATE UNIQUE INDEX ux_categories_owner_name
  ON categories(owner_id, name COLLATE NOCASE) WHERE deleted_at IS NULL;

CREATE TABLE products (
  id                       TEXT PRIMARY KEY,
  owner_id                 TEXT NOT NULL REFERENCES profiles(id),
  category_id              TEXT REFERENCES categories(id),
  name                     TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 80),
  unit                     TEXT NOT NULL CHECK (unit IN ('pc','pack','bottle','box','sachet','kg','g')),
  purchase_price_centavos  INTEGER NOT NULL DEFAULT 0 CHECK (purchase_price_centavos >= 0),
  selling_price_centavos   INTEGER NOT NULL CHECK (selling_price_centavos > 0),
  stock_qty_milli          INTEGER NOT NULL DEFAULT 0 CHECK (stock_qty_milli >= 0),
  min_stock_milli          INTEGER NOT NULL DEFAULT 0 CHECK (min_stock_milli >= 0),
  image_path               TEXT,
  status                   TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','archived')),
  created_at               INTEGER NOT NULL,
  updated_at               INTEGER NOT NULL,
  deleted_at               INTEGER,
  version                  INTEGER NOT NULL DEFAULT 1,
  sync_status              TEXT NOT NULL DEFAULT 'pending',
  sync_error               TEXT,
  CHECK (unit IN ('kg','g') OR (stock_qty_milli % 1000 = 0 AND min_stock_milli % 1000 = 0))
);
CREATE INDEX ix_products_owner_status ON products(owner_id, status);
CREATE INDEX ix_products_category     ON products(category_id);
CREATE INDEX ix_products_name         ON products(name COLLATE NOCASE);
CREATE INDEX ix_products_sync         ON products(sync_status);

CREATE TABLE sales (
  id                        TEXT PRIMARY KEY,
  owner_id                  TEXT NOT NULL REFERENCES profiles(id),
  transaction_no            TEXT NOT NULL,
  transaction_at            INTEGER NOT NULL,
  total_centavos            INTEGER NOT NULL CHECK (total_centavos >= 0),
  amount_received_centavos  INTEGER CHECK (amount_received_centavos IS NULL OR amount_received_centavos >= total_centavos),
  change_centavos           INTEGER CHECK (change_centavos IS NULL OR change_centavos = amount_received_centavos - total_centavos),
  item_count                INTEGER NOT NULL CHECK (item_count > 0),
  source                    TEXT NOT NULL DEFAULT 'sale_form' CHECK (source IN ('sale_form','reduce_stock')),
  status                    TEXT NOT NULL DEFAULT 'completed' CHECK (status IN ('completed','reversed')),
  reversed_at               INTEGER,
  reversal_reason           TEXT,
  created_at                INTEGER NOT NULL,
  updated_at                INTEGER NOT NULL,
  version                   INTEGER NOT NULL DEFAULT 1,
  sync_status               TEXT NOT NULL DEFAULT 'pending',
  sync_error                TEXT,
  UNIQUE (owner_id, transaction_no),
  CHECK ((status = 'reversed') = (reversed_at IS NOT NULL))
);
CREATE INDEX ix_sales_owner_time ON sales(owner_id, transaction_at);
CREATE INDEX ix_sales_sync       ON sales(sync_status);

CREATE TABLE sale_items (
  id                     TEXT PRIMARY KEY,
  sale_id                TEXT NOT NULL REFERENCES sales(id),
  owner_id               TEXT NOT NULL REFERENCES profiles(id),
  product_id             TEXT NOT NULL REFERENCES products(id),
  product_name_snapshot  TEXT NOT NULL,
  unit_snapshot          TEXT NOT NULL,
  quantity_milli         INTEGER NOT NULL CHECK (quantity_milli > 0),
  unit_price_centavos    INTEGER NOT NULL CHECK (unit_price_centavos >= 0),
  unit_cost_centavos     INTEGER NOT NULL CHECK (unit_cost_centavos >= 0),
  subtotal_centavos      INTEGER NOT NULL CHECK (subtotal_centavos >= 0),
  created_at             INTEGER NOT NULL,
  UNIQUE (sale_id, product_id)
);
CREATE INDEX ix_sale_items_sale    ON sale_items(sale_id);
CREATE INDEX ix_sale_items_product ON sale_items(product_id);
-- sale_items sync together with their parent sale (no own sync_status).

CREATE TABLE stock_movements (
  id                     TEXT PRIMARY KEY,
  owner_id               TEXT NOT NULL REFERENCES profiles(id),
  product_id             TEXT NOT NULL REFERENCES products(id),
  movement_type          TEXT NOT NULL CHECK (movement_type IN ('SALE','RESTOCK','ADJUSTMENT','SALE_REVERSAL')),
  quantity_change_milli  INTEGER NOT NULL CHECK (quantity_change_milli <> 0),
  previous_qty_milli     INTEGER NOT NULL CHECK (previous_qty_milli >= 0),
  new_qty_milli          INTEGER NOT NULL CHECK (new_qty_milli >= 0),
  unit_cost_centavos     INTEGER,             -- set on RESTOCK
  reason                 TEXT,
  sale_id                TEXT REFERENCES sales(id),
  created_at             INTEGER NOT NULL,
  sync_status            TEXT NOT NULL DEFAULT 'pending',
  sync_error             TEXT,
  CHECK (new_qty_milli = previous_qty_milli + quantity_change_milli),
  CHECK (
    (movement_type IN ('RESTOCK','SALE_REVERSAL') AND quantity_change_milli > 0) OR
    (movement_type = 'SALE' AND quantity_change_milli < 0) OR
    (movement_type = 'ADJUSTMENT')
  ),
  CHECK ((movement_type IN ('SALE','SALE_REVERSAL')) = (sale_id IS NOT NULL))
);
CREATE INDEX ix_movements_product_time ON stock_movements(product_id, created_at);
CREATE INDEX ix_movements_owner_time   ON stock_movements(owner_id, created_at);
CREATE INDEX ix_movements_sync         ON stock_movements(sync_status);

CREATE TABLE notifications (
  id                   TEXT PRIMARY KEY,
  owner_id             TEXT NOT NULL REFERENCES profiles(id),
  product_id           TEXT NOT NULL REFERENCES products(id),
  notification_type    TEXT NOT NULL CHECK (notification_type IN ('LOW_STOCK','OUT_OF_STOCK')),
  message              TEXT NOT NULL,
  stock_qty_milli      INTEGER NOT NULL,
  is_read              INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0,1)),
  created_at           INTEGER NOT NULL,
  updated_at           INTEGER NOT NULL,
  version              INTEGER NOT NULL DEFAULT 1,
  sync_status          TEXT NOT NULL DEFAULT 'pending',
  sync_error           TEXT
);
CREATE INDEX ix_notifications_time ON notifications(owner_id, created_at);
CREATE INDEX ix_notifications_read ON notifications(is_read);

-- Local-only tables (never synced)
CREATE TABLE product_alert_state (
  product_id  TEXT PRIMARY KEY REFERENCES products(id),
  state       TEXT NOT NULL CHECK (state IN ('AVAILABLE','LOW','OUT')),
  changed_at  INTEGER NOT NULL
);

CREATE TABLE app_meta (            -- device_id, last_sync_at, last_pull_at:<table>, sale counter
  key    TEXT PRIMARY KEY,
  value  TEXT NOT NULL
);

CREATE TABLE sync_conflicts (
  id           TEXT PRIMARY KEY,
  table_name   TEXT NOT NULL,
  record_id    TEXT NOT NULL,
  local_json   TEXT NOT NULL,
  remote_json  TEXT NOT NULL,
  detected_at  INTEGER NOT NULL,
  resolved_at  INTEGER,
  resolution   TEXT CHECK (resolution IN ('keep_local','keep_remote'))
);
```

Notes
- Phase 4: each account gets its own database file, `tindahantrack_<userId>.db`. Signing out keeps the file; signing back in with the same account reopens it; another account on the same phone never sees it.
- Phase 4: SQL stays within SQLite 3.8 features (Android 6 ships 3.8.10): no UPSERT, no RETURNING, no window functions. `INSERT OR REPLACE` is used instead of UPSERT.
- Phase 4: `sale_items` has the same subtotal check as Postgres (`subtotal = (price x qty + 500) / 1000`), and `sales` requires cash received and change to be both empty or both set and consistent.
- Phase 7: the notification step is its own screen after the PIN offer ("Get stock alerts"), shown once per owner and skipped when notifications are already allowed. The bell on Home opens the alert list; tapping a phone pop-up opens the product. Status bar icon: `res/drawable/ic_stat_alert.xml` (kept in release builds by `res/raw/keep.xml`).
- Phase 4: the separate "Preparing" screen (S05) is not needed yet: the database opens in well under a second behind the loading screen. Phase 7 adds the notification-permission explanation and Phase 9 the cloud restore, at which point S05 returns.
- Stock is changed only inside repository transactions that also insert a `stock_movements` row, so `stock_qty_milli` always equals the last movement's `new_qty_milli`. A debug check in Phase 11 verifies this for every product.
- The PIN hash is **not** in SQLite. It lives in Android secure storage.

---

## 8. Supabase PostgreSQL schema and RLS

Same tables and columns with Postgres types. Differences:

| SQLite | Postgres |
|---|---|
| `TEXT` UUID | `uuid` |
| `INTEGER` centavos / milli | `bigint` |
| `INTEGER` epoch ms | `timestamptz` |
| `INTEGER` 0/1 | `boolean` |
| `sync_status`, `sync_error` | not present (local concept) |
| | `server_updated_at timestamptz not null default now()` set by trigger on insert/update, used for pulls |
| `owner_id` | `uuid not null default auth.uid() references auth.users(id)` |

Local-only tables (`product_alert_state`, `app_meta`, `sync_conflicts`) do not exist in Postgres.

### 8.1 Example table

```sql
create table public.products (
  id                       uuid primary key,
  owner_id                 uuid not null default auth.uid() references auth.users(id) on delete cascade,
  category_id              uuid,
  name                     text not null check (length(btrim(name)) between 1 and 80),
  unit                     text not null check (unit in ('pc','pack','bottle','box','sachet','kg','g')),
  purchase_price_centavos  bigint not null default 0 check (purchase_price_centavos >= 0),
  selling_price_centavos   bigint not null check (selling_price_centavos > 0),
  stock_qty_milli          bigint not null default 0 check (stock_qty_milli >= 0),
  min_stock_milli          bigint not null default 0 check (min_stock_milli >= 0),
  image_path               text,
  status                   text not null default 'active' check (status in ('active','archived')),
  created_at               timestamptz not null,
  updated_at               timestamptz not null,
  deleted_at               timestamptz,
  version                  integer not null default 1,
  server_updated_at        timestamptz not null default now(),
  unique (id, owner_id),
  foreign key (category_id, owner_id) references public.categories (id, owner_id)
);
create index on public.products (owner_id, server_updated_at);
```

Composite foreign keys `(x_id, owner_id)` are used on every child table (`products -> categories`, `sale_items -> sales`, `sale_items -> products`, `stock_movements -> products`, `notifications -> products`). This stops a row from pointing at another owner's record, which RLS alone does not prevent on foreign keys.

`profiles` rows are created by a trigger on `auth.users` insert. The `settings` row is created by the app during store setup (Phase 4) and uploaded like any other row, because the store name is entered on the phone first.

Phase 3 note: "signed in" on the phone is remembered locally (`DeviceOwnerStore`), not taken from the Supabase session. Supabase access tokens expire after about an hour and cannot be refreshed offline; using the session would send an offline owner back to the welcome screen. The cloud session is only needed for sync.

### 8.2 Row Level Security

Enabled on **every** table. Policy pattern (shown for `products`):

```sql
alter table public.products enable row level security;

create policy "products_select_own" on public.products
  for select to authenticated using (owner_id = (select auth.uid()));

create policy "products_insert_own" on public.products
  for insert to authenticated with check (owner_id = (select auth.uid()));

create policy "products_update_own" on public.products
  for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));
-- No delete policy: soft deletion only.
```

| Table | select | insert | update | delete |
|---|---|---|---|---|
| profiles | own | trigger only | own | no |
| settings | own | own | own | no |
| categories | own | own | own | no |
| products | own | own | own | no |
| sales | own | own | own (status reversal only, enforced by trigger) | no |
| sale_items | own | own | **no** (immutable) | no |
| stock_movements | own | own | **no** (immutable) | no |
| notifications | own | own | own (`is_read`) | no |

The app uses only the Supabase URL and the **publishable (anon) key**, passed at build time with `--dart-define`. The service-role key is never in the app or the repository.

### 8.3 Sync RPC functions (`security invoker`, so RLS still applies)

- `push_rows(table_name text, rows jsonb) returns table(id uuid, result text)` for `settings`, `categories`, `products`, `notifications`.
  - New id -> insert -> `applied`.
  - Existing id and incoming `version` > server `version` -> update -> `applied`.
  - Existing id, same version, same content -> `duplicate` (safe re-upload).
  - Otherwise -> `conflict`, returns the server row.
- `push_sale(sale jsonb, items jsonb) returns text`: inserts the sale and all its items in **one server transaction**. Existing id -> `duplicate`. Status update to `reversed` uses the same version rule.
- `push_movements(rows jsonb)`: `insert ... on conflict (id) do nothing`. Append-only, so retries are always safe.

---

## 9. Entity relationships

```mermaid
erDiagram
  PROFILES ||--|| SETTINGS : has
  PROFILES ||--o{ CATEGORIES : owns
  PROFILES ||--o{ PRODUCTS : owns
  PROFILES ||--o{ SALES : owns
  CATEGORIES |o--o{ PRODUCTS : groups
  SALES ||--|{ SALE_ITEMS : contains
  PRODUCTS ||--o{ SALE_ITEMS : "sold as"
  PRODUCTS ||--o{ STOCK_MOVEMENTS : "changed by"
  SALES |o--o{ STOCK_MOVEMENTS : "caused"
  PRODUCTS ||--o{ NOTIFICATIONS : "alerts about"
  PRODUCTS ||--o| PRODUCT_ALERT_STATE : "local only"
```

(VS Code needs the "Markdown Preview Mermaid Support" extension to draw this.)

In words
- One owner has one settings row, many categories, products, sales, movements and notifications.
- A product belongs to zero or one category.
- A sale has one or more sale items. Each item points to a product but also keeps the product's name, unit, price and cost at the time of sale.
- Every stock change on a product is one stock movement. SALE and SALE_REVERSAL movements point to their sale.

---

## 10. Synchronization strategy

### 10.1 Is the internet actually working?

`connectivity_plus` only says Wi-Fi or mobile data is turned on. It does not mean the internet works (e.g., load ran out, captive portal). So:

1. `connectivity_plus` reports a change -> wait 3 seconds.
2. Probe: `GET {SUPABASE_URL}/auth/v1/health` with a 5 second timeout.
3. Only a successful probe sets the status to **Online**. Any failure or timeout -> **Offline**.
4. Even when "Online", every sync call can still fail; failures are expected and handled.

### 10.2 When sync runs

- App start (after the UI is shown).
- Connection comes back (after the probe passes).
- 10 seconds after the last local change (debounced).
- Every 15 minutes while the app is open.
- "Sync now" in Settings.
- Only one sync runs at a time (a simple lock).
- v1 does **not** sync while the app is closed. Changes wait on the phone until it is opened with internet. (Background sync with WorkManager can be added after v1.)

### 10.3 Push (phone -> cloud)

Order follows foreign keys:

```
settings -> categories -> products -> sales (+ sale_items) -> stock_movements -> notifications
```

For each table: read up to 100 rows where `sync_status IN ('pending','failed')`, send them, and apply each result:

| Result | Local action |
|---|---|
| `applied` / `duplicate` | `sync_status = 'synced'` **only if** the row's `version` hasn't changed since it was read (otherwise it stays pending for the next round) |
| `conflict` | Save to `sync_conflicts`, keep local row as is, show it in Sync & Backup |
| Network error / timeout / 5xx | Leave pending, stop this round, retry with backoff |
| 401 (session expired) | Try refreshing the session; if that fails, stop sync and show "Sign in again to back up" |
| 4xx validation error | `sync_status = 'failed'`, save the message in `sync_error`, continue with other rows |

### 10.4 Retry and backoff

Delays between failed rounds: 5 s, 15 s, 1 min, 5 min, then every 15 min. Reset after any successful round. "Sync now" skips the wait.

### 10.5 Pull (cloud -> phone)

- Per table, ask for rows with `server_updated_at > last_pull_at:<table>` (server time, so the phone's clock doesn't matter).
- For each row:
  - Not on the phone -> insert as `synced`.
  - On the phone and `synced`, server version higher -> overwrite.
  - On the phone and `pending`, server version higher -> conflict.
  - Otherwise ignore.
- Used normally after push (usually returns nothing for a one-phone store), and fully for **Restore from cloud** on a new phone.
- After a pull, alert states are recomputed **without** sending notifications.

### 10.6 Conflicts

With one owner on one phone, conflicts should only happen after a restore or if the account is used on a second phone.

- Ledger rows (`sales`, `sale_items`, `stock_movements`) never conflict: they are immutable and identified by UUID, so both sides are simply kept.
- Editable rows (`products`, `categories`, `settings`, `notifications`) use the version rule above. The owner chooses "Keep this phone's version" (local version bumped above the server's and pushed) or "Keep cloud version" (local overwritten).
- For products, the screen shows both stock numbers side by side so the owner can pick the correct count.

### 10.7 What the owner sees

`SyncStatusChip` on Home plus the Sync & Backup screen (Section 5.8). "Last backed up" updates only after a round where every pending row was confirmed.

### 10.8 Backup and restore (file)

- Backup: `VACUUM INTO '<app documents>/tindahantrack-backup-YYYYMMDD-HHmm.db'`, then share or save it with the Android share sheet.
- Restore: pick a file -> open it read-only -> check `user_version`, required tables and that `owner_id` matches the signed-in account -> make a safety backup of the current DB -> close the DB -> replace the file -> reopen -> recompute alert states -> reload all screens.
- Not included in v1 backups: product photos and the PIN (see open decisions).

---

## 11. Packages and Android permissions

Exact versions are checked on pub.dev and added with `flutter pub add` in Phase 2. Nothing is pinned from memory.

| Package | Purpose | Requested in brief? |
|---|---|---|
| `supabase_flutter` | Auth + database client | Yes |
| `sqflite` | Local database | Yes |
| `path_provider`, `path` | DB and file paths | Yes |
| `provider` | State management | Yes |
| `flutter_local_notifications` | Stock alerts | Yes |
| `intl` | Peso and date formatting | Yes |
| `fl_chart` | Reports | Yes |
| `connectivity_plus` | Network changes | Yes |
| `uuid` | UUID v4 IDs | **New** |
| `crypto` | Salted PIN hash | **New** |
| `flutter_secure_storage` | Store PIN hash | **New** |
| `image_picker` | Optional product photo | **New** |
| `file_picker` | Choose a backup file to restore | **New** |
| `share_plus` | Save/share backup file | **New** |
| ~~`phosphor_flutter`~~ | Dropped in Phase 2: v2.1.0 (last release May 2024) does not compile on Flutter 3.44. Built-in Material outlined icons are used through `lib/core/theme/app_icons.dart`. | Removed |

Android setup (Phase 2 and 7)
- `INTERNET` permission in `AndroidManifest.xml`.
- `POST_NOTIFICATIONS` permission plus a runtime request on Android 13+.
- `CAMERA` only if photos can be taken in-app (`image_picker` handles the request).
- Core library desugaring enabled in `android/app/build.gradle(.kts)` (required by `flutter_local_notifications`).
- `minSdk 23` (required by `flutter_secure_storage`), target the latest stable SDK.
- `compileSdk 37`, Android Gradle Plugin 9.1.1 and Gradle 9.3.1 (required by `flutter_local_notifications` 23.x).
- Notification channel `stock_alerts`, high importance.

---

## 12. Prioritized development checklist

P0 = required for v1. P1 = should have for v1. Each phase ends with your review before the next starts.

### Phase 2: Flutter project and design system
- [ ] P0 `flutter create` with package name `ph.tindahantrack`, Android only
- [ ] P0 Add packages, desugaring, minSdk, manifest permissions
- [ ] P0 Bundle Figtree font
- [ ] P0 `app_colors`, `app_typography`, `app_spacing`, `app_theme`
- [ ] P0 Core widgets: `AppButton`, `StockBadge`, `MoneyText`, `QuantityInput`, `MoneyInput`, `EmptyState`, `ErrorState`, `SkeletonBlock`, `ConfirmSheet`
- [ ] P0 `money.dart`, `quantity.dart`, `stock_state.dart` with unit tests
- [ ] P0 App shell with bottom navigation and empty tabs
- [ ] P1 A hidden "component gallery" screen to review all widgets on a real phone

### Phase 3: Supabase
- [ ] P0 Create project, enable email + password auth
- [ ] P0 SQL migration: tables, composite FKs, indexes, triggers, `server_updated_at`
- [ ] P0 RLS on every table, policies per Section 8.2
- [ ] P0 RPCs `push_rows`, `push_sale`, `push_movements`
- [ ] P0 RLS test: a second test user cannot read or write the first user's rows
- [ ] P0 `--dart-define` config, no keys committed
- [ ] P0 Onboarding screens S01 to S06 wired to `AuthService`

### Phase 4: SQLite and repositories
- [ ] P0 `AppDatabase` with PRAGMAs, migration v1, migration runner for future versions
- [ ] P0 DAOs for every table, accepting a transaction executor
- [ ] P0 Repositories with `Result` return type, `LocalChangeBus`, pending marking
- [ ] P0 Tests: CHECK constraints reject negative stock, bad units, bad totals; failed transaction rolls back everything

### Phase 5: Dashboard and products
- [ ] P0 Product list with search, category chips, stock filter
- [ ] P0 Add/Edit product with validation and opening-stock movement
- [ ] P0 Product detail with movement history
- [ ] P0 Archive / restore
- [ ] P0 Categories screen
- [ ] P0 Dashboard tiles, recent lists, quick actions, live refresh on changes
- [ ] P1 Product photo (local)

### Phase 6: Add stock and reduce stock
- [ ] P0 `InventoryRepository.addStock` / `reduceStock` in transactions
- [ ] P0 Sheets I01, I02, I03 with confirmation and live preview
- [ ] P0 "Sold to customer" creates a one-item sale
- [ ] P0 Optional cost update on restock
- [ ] P0 Tests: cannot reduce below zero, decimals only for kg/g

### Phase 7: Low-stock notifications
- [x] P0 Notification channel, permission flow with explanation
- [x] P0 `StockAlertService` with the transition table from Section 6.2
- [x] P0 Evaluate after each change and on app open
- [x] P0 Notification list screen, unread badge, mark read
- [x] P0 Preference toggles
- [x] P0 Tests for every transition row, including min stock edits

### Phase 8: Sales
- [x] P0 `SalesRepository.createSale` (one transaction, price + cost snapshot)
- [x] P0 Record sale screen, cash received and change
- [x] P0 Double-tap protection with pre-created sale ID
- [x] P0 Sales history with date ranges and day totals
- [x] P0 Sale detail and reverse sale (one transaction, SALE_REVERSAL movements)
- [x] P0 Tests: totals, rounding, rollback when one line has too little stock, reversal restores stock exactly
- Phase 8 notes: reversal returns stock even to archived products and is refused a second time; the sale is kept with status `reversed`. The success screen also links to the sale detail. Leaving Record sale with products added asks "Discard this sale?".

### Phase 8b: Barcode scanner (added on request)
- [x] `mobile_scanner` 7.5 with the bundled ML Kit reader (works offline from first use, about 3-10 MB larger app)
- [x] Optional `products.barcode` (local schema version 2; Supabase `0002_product_barcode.sql` adds the column, a per-owner unique index and the updated `push_products`)
- [x] Scan on the product form; continuous scanning on Record sale (each scan adds 1); search also matches an exact barcode
- [x] A barcode belongs to one product per owner, archived products included
- [x] Tests: upgrade 1 -> 2 keeps data, uniqueness, trim, search, form check

### Phase 9: Sync
- [x] P0 `ConnectivityService` with health probe
- [x] P0 `SyncService` push in FK order, result handling, version check before marking synced
- [x] P0 Backoff and single-run lock
- [x] P0 Pull and Restore from cloud
- [x] P0 Conflict storage and resolution UI
- [x] P0 `SyncStatusChip` and Sync & Backup screen
- [x] P0 Tests: same sale pushed twice -> one server row; network drop mid-push -> no loss, no duplicates
- Phase 9 notes: pull pages by (server_updated_at, id) so equal timestamps are never skipped; the cursor keeps the server's exact microsecond text. A batch the server refuses is retried row by row to find the bad row. Rows with an open conflict are not re-sent until the owner chooses. Store setup on a new phone first tries "Restore from cloud". Known limit: two phones selling the same day can produce the same transaction number; the server refuses the second (shown under Problems).

### Phase 10: Reports, backup, restore
- [x] P0 `ReportRepository` SQL aggregates (exclude reversed sales)
- [x] P0 Reports screen: period switch, revenue vs profit tiles, chart, best sellers, inventory value, limitations note
- [x] P0 Backup file export and validated restore with safety copy
- [x] P1 Archived products list, renamed **Trash** at the owner's request: "Delete" moves a product to the Trash; the Trash has Restore, Delete forever (soft delete with `deleted_at`, synced, frees the name and barcode) and Empty Trash
- [ ] P1 Settings: lock timing (not built yet)
- Phase 10 notes: backups copy the database file and its write-ahead log inside a transaction, then fold them into one file (`VACUUM INTO` needs SQLite 3.27; Android 6 has 3.8). After a file restore every row is offered to the cloud again, so differences show up as conflicts instead of being silently overwritten.

### Phase 11: Testing
- [x] P0 Unit tests: money, quantity, stock state, alert transitions
- [x] P0 Repository tests on an in-memory SQLite DB
- [x] P0 Stock integrity check: every product's stock equals the sum of its movements (`IntegrityCheck`; logged at app open in debug builds). The sum is used instead of "last movement" because ordering by time breaks when the phone clock changes or rows come back from the cloud.
- [x] P0 **Airplane-mode script on a real phone** (done Nov 26, 2026 on the owners Samsung: add, restock, sell 12 with low-stock pop-up, reverse, sell 3, force-stop and reopen offline with 9 waiting; reconnect synced in ~10 s with 0 waiting/failed/conflicts): create products, restock, sell, reverse, get alerts, restart app, all with no internet; then reconnect and confirm everything reaches Supabase exactly once (the same flow passes in `test/phase11_integrity_test.dart` against the fake cloud)
- [x] P0 Kill-the-app test during a sale: the database files copied mid-sale (what a killed app leaves) open with no sale and unchanged stock; a failure halfway through saves nothing
- [x] P0 Large font (130%) and small screen (360 dp wide) check: `test/large_text_small_screen_test.dart` opens every screen at 360 dp x 1.3 and 320 dp x 1.0. Fixed overflows in the product row, sale row, stock badge, best-sellers header, inventory value, product info rows and the Alerts top bar.
- [x] P1 1,000 products / 10,000 sales performance check: slowest load 89-140 ms on desktop (monthly report)

### Phase 12: APK
- [x] P0 App icon and name
- [x] P0 Release keystore (kept outside the project in `~/TindahanTrack-keys/`, with `key.properties` and a README; the owner must back that folder up). The release build refuses to build without it.
- [x] P0 `flutter build apk --release --split-per-abi --dart-define-from-file=config/supabase.json`
- [ ] P0 Install and smoke-test on a real phone (needs a one-time uninstall of the debug build: different signing key)
- [x] P1 Short owner guide (one page): `docs/OWNER-GUIDE.md`
- [x] Added at the owner's request: owner photo on Home (phone only) and a daily selling streak card
- [x] Fixed: a product deleted forever and reopened from an old alert offered "Delete forever" again and showed "Couldn't save"

---

## 13. Open decisions that need your answer

My recommendation is listed first for each.

1. **First launch needs internet once** to create or sign in to the account, then everything works offline. (Alternative: allow starting fully offline and connect an account later. This adds account-linking complexity.)
2. **Sign-in method: email + password.** (Phone/SMS OTP needs a paid SMS provider.)
3. **Product photos are stored on the phone only in v1** (not uploaded, not in backups). Cloud photo backup via Supabase Storage can come after v1.
4. **App text in English**, kept in one file so Filipino/Taglish can be added later.
5. **Approve the extra packages** in Section 11: `uuid`, `crypto`, `flutter_secure_storage`, `image_picker`, `file_picker`, `share_plus`, `phosphor_flutter`.
6. **Reduce stock -> "Sold to customer" creates a sale**, so those sales show up in sales history and reports.
7. **Add "Record sale" as a fourth quick action on Home**, since it is likely the most common task.
8. **minSdk 23 (Android 6.0 and newer).**
9. **Grams are priced per gram.** For loose goods like rice or sugar, using kg with decimals (e.g., 0.25 kg) is clearer. Keep `g` anyway?
10. **Weeks start on Monday** in reports.
