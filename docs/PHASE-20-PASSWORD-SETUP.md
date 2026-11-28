# Phase 20: one-time Supabase setup for "Forgot password?"

The app emails a **code** for a forgotten password. Supabase's standard reset
email only has a link, so change it once to show the code.

## 1. Put the code in the reset email

1. Open your project at supabase.com.
2. Go to **Authentication → Emails** (or **Email Templates**) → **Reset Password**.
3. Set the **Subject** to:

   ```
   Your TindahanTrack reset code
   ```

4. Replace the **Body** with:

   ```html
   <h2>Reset your TindahanTrack password</h2>
   <p>Type this code in the app:</p>
   <p style="font-size:28px;font-weight:bold;letter-spacing:4px">{{ .Token }}</p>
   <p>The code works for 1 hour. If you didn't ask for it, ignore this email.</p>
   ```

5. Click **Save**.

## 2. Password length (optional)

**Authentication → Sign In / Providers → Email**: set **Minimum password
length** to **8**. Leave **Required characters** on "No required characters".
The app already asks for a symbol. Supabase's own symbol setting also requires
capital letters, which would refuse passwords like `kerlyn@store`.

## 3. Good to know

- Supabase's built-in email sender only sends a few emails per hour, and only
  to the email addresses of your Supabase project's team. Your own email works.
  If other store owners use your project later, add your own email sender
  (Authentication → Emails → SMTP settings).
- Check the **Spam** folder if the code doesn't arrive in a minute.
- Your current password still works for signing in. The new rule (8+
  characters with a symbol) applies when you create, change or reset a
  password.
