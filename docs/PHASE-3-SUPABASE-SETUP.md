# Phase 3: Supabase setup steps

Do these once. They take about 10 minutes.

## 1. Create the project

1. Go to supabase.com and sign in.
2. **New project**. Name: `tindahantrack`. Region: **Southeast Asia (Singapore)**.
3. Save the database password somewhere safe (you won't need it in the app).
4. Wait until the project says it is ready.

## 2. Sign-in settings

Dashboard > **Authentication** > **Sign In / Providers** > **Email**:

- **Enable Email provider**: on.
- **Confirm email**: **off** (recommended). With it on, the owner must click a link in an email before the first sign-in. The app handles this, but it is an extra step for a single-owner store app.
- **Minimum password length**: 8 (matches the app).

Save.

## 3. Create the tables and security rules

1. Dashboard > **SQL Editor** > **New query**.
2. Open `supabase/migrations/0001_init.sql` in VS Code, copy everything, paste, **Run**.
3. Expect "Success. No rows returned."

If you see an error, copy the full message and send it to me. Do not run the file twice: the second run fails with "already exists" because the tables are there.

## 4. Check the security rules

1. **New query** again.
2. Paste all of `supabase/tests/rls_check.sql`, **Run**.
3. Expect one row: **ALL CHECKS PASSED**.

This creates two pretend owners inside a transaction, checks that neither can see or change the other's data, checks duplicate uploads are ignored, then rolls everything back. Nothing is left behind.

## 5. Connect the app

1. Dashboard > **Project Settings** > **API Keys**.
2. Copy the **Project URL** (also under Project Settings > Data API) and the **Publishable key** (`sb_publishable_...`). If your project only shows legacy keys, use the **anon public** key.
3. **Never copy the secret / service_role key.** It bypasses every security rule. The app refuses to start if it is given one.
4. In VS Code, copy `config/supabase.example.json` to `config/supabase.json` and paste your two values:

   ```json
   {
     "SUPABASE_URL": "https://abcdefghijkl.supabase.co",
     "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_..."
   }
   ```

   `config/supabase.json` is git-ignored, so it is never committed.

## 6. Run

- VS Code: **Run and Debug** > **TindahanTrack (debug)**, or
- Terminal: `flutter run --dart-define-from-file=config/supabase.json`

Without step 5 the app opens on a "Cloud settings missing" screen instead of the welcome screen.
