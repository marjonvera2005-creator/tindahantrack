# Phase 20: one-time Supabase setup for "Forgot password?"

Free Supabase projects can't edit email templates (since June 2026) unless
they add their own email sender. So the app uses Supabase's standard reset
email and its **Reset password** link, which opens the app.

## The one step: allow the app's link

1. Open your project at supabase.com.
2. Go to **Authentication → URL Configuration**.
3. Under **Redirect URLs**, click **Add URL** and paste:

   ```
   ph.tindahantrack://reset-password
   ```

4. Click **Save**.

## How the owner uses it

1. Sign in screen → **Forgot password?** → type the email → **Send reset email**.
2. Open the email **on the same phone** and tap **Reset password**.
3. TindahanTrack opens on **Choose a new password**. New passwords need 8+
   characters and a symbol like @ # !.

## Good to know

- Open the link on the phone where you tapped "Forgot password?". A link
  opened on a computer or another phone won't work. Ask again from that phone.
- Supabase's built-in email sender only sends a few emails per hour, and only
  to your Supabase project team's email addresses. Check **Spam** too.
- If you later add your own email sender (SMTP), you can also change the
  reset email to show a code with `{{ .Token }}`; the app has a "The email
  has a number code instead" option for that.
- Your current password still works for signing in.
