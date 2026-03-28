# Supabase Email OTP Setup

This project uses email OTP entry in the iOS app, so Supabase email templates must render `{{ .Token }}` instead of `{{ .ConfirmationURL }}`.

## Repo-backed local config

The local Supabase CLI config points both templates to token-based HTML files:

- `supabase/templates/magic_link_otp.html`
- `supabase/templates/confirmation_otp.html`

Configured in:

- `supabase/config.toml`

## Hosted project setup

For the hosted project, update the same two templates in the Supabase Dashboard:

1. `Authentication` -> `Email Templates` -> `Magic Link`
2. `Authentication` -> `Email Templates` -> `Confirm signup`

Use the corresponding HTML from this repo, or paste this minimal version:

```html
<h2>Your SparkEvo code</h2>
<p>Enter this 6-digit code in the app:</p>
<div style="font-size: 32px; font-weight: 700; letter-spacing: 6px; margin: 16px 0;">
  {{ .Token }}
</div>
<p>This code will expire soon. If you did not request it, you can ignore this email.</p>
```

## Important

Do not use these variables for the OTP entry flow:

- `{{ .ConfirmationURL }}`
- `{{ .TokenHash }}`

Those produce link-based verification flows instead of the 6-digit code required by the app UI.
