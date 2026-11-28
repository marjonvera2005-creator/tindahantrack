# TindahanTrack: Phase 2 Plan (store helpers)

Version 1.0 (Phases 1 to 12) is on the owner's phone. This plan adds what the owner asked for after using it. As before, each phase starts only after the owner says "start Phase N", and each ends with tests, a check of the stock rule, and an install with data kept (`adb install -r`, same release key).

Expiry dates and end-of-day closing were left out at the owner's request.

## Order and why

| Phase | What | Online database change? | Size |
|---|---|---|---|
| 13 | **Fix two-phone receipt numbers** + Count stock screen + Link barcodes by scanning | No | Medium |
| 14 | Quick sale + Restock list + Bulk price editing | No | Medium |
| 15 | Tingi (buy by box/pack, sell per piece) | Yes (2 product columns) | Medium |
| 16 | Utang / listahan | Yes (2 new tables, 2 sale columns) | Large |
| 18 | Filipino / Taglish app text | No | Large (mostly translation) |

Phases 13 and 14 need no new SQL in Supabase. Phases 15 and 16 each come with one SQL file for the owner to run in Supabase **before** installing (same as `0002_product_barcode.sql`).

---

## Phase 13: two-phone fix, Count stock, Link barcodes (done 2026-11-26)

Done notes:
- Receipts are now `YYMMDD-K7-001` (phone code from the device id). A refused number is renumbered and resent at once; a pulled sale whose number clashes with an unsent local sale makes the local one renumber.
- Found while testing: two phones selling the same product made a product *conflict* every time. Now a difference only in stock is not a conflict: the phone takes the other fields from the server and sets stock = sum of all movements after each pull (`SyncStore.recalculateStock`), then uploads in the same round. Real disagreements (price, name...) still ask the owner.
- Count stock validates every number before writing (an Err inside a transaction does not roll back earlier writes).

### 13.1 Two-phone receipt numbers (bug fix, do first)
- **Problem:** receipt numbers are `YYMMDD-NNN`, counted per phone. With two phones on one account, both make `261126-001`. Supabase requires the number to be unique, so it refuses the second phone's sale; that sale (and its stock change) never reaches the other phone.
- **Fix:** each phone gets a short code at first start (2 letters from its device id, e.g. `K7`). Phone receipts become `261126-K7-001`. Old receipts keep their numbers. If a number is still refused, the phone renumbers that sale (same id, next free number) and sends it again.
- Existing failed sales (if any) are fixed by the same renumber step on the next sync.
- Tests: two fake phones selling on the same day both reach the fake cloud; stock matches on both.

### 13.2 Count stock screen
- Products → **Count stock**. Every active product, grouped by category, with a number box for "counted now" (empty = not counted). A search box and category chips.
- **Save counts** writes, in one transaction per product, an ADJUSTMENT movement "Stock count" for the difference (+ or -). Skipped if the count equals the current stock. The stock rule (stock = sum of movements) still holds.
- Shows "12 products changed" afterwards. Works offline.

### 13.3 Link barcodes by scanning
- When a scan finds no product (in Record sale, or the new Products → **Link barcodes** mode), the app asks **"Which product is this?"**. It shows a product picker, then saves the barcode to that product and (in Record sale) adds it to the sale.
- Link barcodes mode: the camera stays open; scan a package, pick the product, next.

## Phase 14: Quick sale, Restock list, Bulk prices (done 2026-11-26)

Done notes: Quick sale is a per-phone setting (app_meta). Restock suggestion = max(7 days of the last 14 days' sales, 2 x alert level) - stock, rounded up to whole units; no suggestion without sales or an alert level. Edit prices validates all rows before writing.

### 14.1 Quick sale
- Setting: **Quick sale** (off by default). When on, the scanner screen gets a **Finish sale** button: it records the sale with no confirm step and shows the total, change and stock left.
- Cash received is optional, as now.

### 14.2 Restock list
- Home → Low/Out tiles and Products → **Restock list**: every Low or Out product, grouped by category, with stock now and how much sold in the last 14 days. A suggested amount = enough for 7 days of sales, minus stock (owner can change it).
- **Share** sends the list as text (Messenger/SMS) to a supplier or helper.

### 14.3 Bulk price editing
- Products → **Edit prices**: a list (filter by category) with price and cost boxes side by side; **Save** updates only changed rows. Option "raise all shown by ₱__ or __%".
- Past sales keep their old prices (they store their own price).

## Phase 15: Tingi (pack to piece) (done 2026-11-26)

Done notes: a pack price must split exactly into pieces (price x 1000 % size == 0), because sale lines are saved per piece and the subtotal rule is price x quantity. The app shows a clear message otherwise. Add stock and Record sale can switch between pieces and packs.

- A product can have a **pack**: name (box/pack/ream...) and how many pieces are in it (e.g. Marlboro: 1 pack = 20 sticks; Mentos: 1 box = 50 pcs).
- **Add stock** lets the owner type packs or pieces ("2 boxes" = +100 pcs). Stock, sales and reports stay in pieces.
- Optional pack selling price, so a customer can buy a whole pack in Record sale ("1 box" line = 50 pcs at the pack price).
- Database: `products.pack_name`, `products.pack_size_milli`, `products.pack_price_centavos`. SQL file `0003_product_pack.sql`. Local schema version 3.

## Phase 16: Utang / listahan (done 2026-11-26)

Done notes: balance is never stored (utang sales completed - payments not voided). Payments are voided, never deleted. A payment may not exceed the balance. Customers can be removed only at zero balance. If the server lacks the new tables (0004 not run), sync skips them (`SyncNotSetUp`), shows a notice in Sync & Backup, and uploads them once the SQL is run. **Run 0003 and 0004 before using utang**, otherwise utang sales uploaded meanwhile are stored on the server as cash.

- **Customers**: name, phone (optional), note. Customers tab or Home tile "Utang: ₱1,240 (6 customers)".
- **Record sale** gets "Paid with: Cash / Utang". Utang needs a customer. Stock is reduced the same way.
- **Payments**: on a customer's page, "Record payment ₱__" (partial is fine). Balance = utang sales − reversed − payments.
- A customer's page shows the history (sales and payments) and the balance; **Share** sends a reminder text ("Hi Aling Rosa, your utang at Kerlyn is ₱320.").
- Reports: sales split into cash and utang; "Collected today".
- Reversing an utang sale lowers the balance.
- Database: new `customers` and `customer_payments` tables, and `sales.payment_method` ('cash' or 'utang') + `sales.customer_id`. Synced like everything else, with the same RLS (owner only). SQL file `0004_utang.sql`. Local schema version 4.
- Decision needed: a credit limit per customer? (Recommended: optional limit; the app warns but lets the owner go over.)

## Phase 18: Filipino / Taglish (done 2026-11-26)

Done notes: AppStrings members are getters now; Taglish lives in `app_strings_tl.dart` (`taglishTexts` + `TaglishStrings` functions), English is the fallback. A conversion script checked every Taglish key and signature against AppStrings. Saved per phone (KeyValueStore `app_language`); changing it rebuilds the app at Home. Developer-only screens stay English. The owner should review the wording.

- Settings → **Language: English / Taglish**.
- All app text already lives in `AppStrings`; it gets a second set of texts. About 470 entries.
- Decision needed: **Taglish** (everyday mix, e.g. "I-record ang benta", "Kulang na ang stock") or **pure Filipino**? Recommended: Taglish, easier to read for most store owners. The owner (or someone they trust) should review the wording before release.

## Phase 19: Staff mode (done 2026-11-28)

Done notes: schema v5 (`staff` table, `sales.staff_id`), Supabase `0005_staff.sql` (table, RLS, `push_staff`, `push_sale` with `staff_id`). Staff PINs are PBKDF2 hashes, synced so they work on the second phone; same length as the owner's PIN. The PIN screen checks the owner's PIN first, then staff PINs (one shared wrong-try counter). Staff mode: tabs Home/Products/Sales, a "Staff: name · Lock" bar; hidden: costs, profit, product edit/add/delete, stock add/reduce, barcode linking, void/return, customer edit/remove, payment void, Reports, Settings. Removing a staff member locks their open session (also after sync from the other phone).

## Phase 20: Passwords, faster price updates, staff returns (done 2026-11-28)

Done notes: `PasswordRule` (8+ characters, at least one symbol) for create, change and reset; signing in with an older password still works. Forgot password emails a code (`resetPasswordForEmail`, then `verifyOTP(type: recovery)` and `updateUser`); the reset email template must show `{{ .Token }}` (docs/PHASE-20-PASSWORD-SETUP.md). Settings → Account → Change password re-checks the current password first. The sign-in screen tells staff not to type their PIN there. Sync runs every 2 minutes while the app is open (was 15) and whenever the app comes back on screen, so a price changed on one phone shows on the other quickly. Staff can return items and reverse a sale as "Customer returned items" only; the reason records "(by name)".

---

## Open decisions (answers needed before the phase that uses them)

1. Phase 16: credit limit per customer? **Recommended: optional limit, warn only.**
2. Phase 18: Taglish or pure Filipino? **Recommended: Taglish.**
3. Phase 14: Quick sale on or off by default? **Recommended: off, the owner turns it on.**
