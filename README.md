# FinancePro

A web accounting app for small businesses, in English, Russian and Tajik. It has a chart of accounts with opening balances, a multi-line general journal (edit and reverse), general ledger, trial balance, financial statements, budgets, invoices and bills with VAT, due dates and an aging report, period locking, a visual dashboard, a profile and wallet, Excel import/export (exports look like the tables on screen, in the chosen language), and encrypted backups.

Each user has a private account. Data is stored in Supabase with row-level security, so users can only ever read their own records.

## Files

| File | What it is |
|---|---|
| `index.html` | The whole app (frontend) |
| `schema.sql` | Database setup for Supabase (backend). Safe to run more than once |
| `supabase.js`, `xlsx.min.js`, `cpexcel.js` | Libraries, kept in the repo so the app needs no outside servers (`xlsx.min.js` is xlsx-js-style, Apache-2.0, see `LICENSE-xlsx-js-style`) |

## Setup

1. **Database:** in Supabase open **SQL Editor → New query**, paste all of `schema.sql` and click **Run**.
2. **Keys:** the `window.FP_CONFIG` line near the top of `index.html` holds the Supabase Project URL and the **publishable** key. The publishable key is designed to be public, because the database rules protect the data. Never put a `secret` or `service_role` key in this file.
3. **Website (GitHub Pages):** in this repository open **Settings → Pages**. Under *Build and deployment* choose **Deploy from a branch**, branch **main**, folder **/ (root)**, then **Save**. After a minute or two the app is live at `https://YOUR-USERNAME.github.io/financepro/`.
4. **Tell Supabase the address:** in Supabase open **Authentication → URL Configuration**. Set **Site URL** to the GitHub Pages address and add it under **Redirect URLs** too. Without this, confirmation and password-reset emails point to the wrong place.
5. **Become admin:** register in the app first. Then run this in the Supabase SQL Editor with your own email:
   ```sql
   insert into public.app_admins (user_id) select id from auth.users where email = 'YOUR_EMAIL' on conflict do nothing;
   ```
   Sign out and in again, and an **Admin** item appears in the menu.
6. **Email:** Supabase's built-in email sender allows only a few emails per hour. Before inviting friends, add your own sender under **Authentication → SMTP Settings**.

## Admin

The admin can see the user list (email, sign-up date, last sign-in, last save), block and unblock users, and post announcements that all users see at the top of the app. The admin **cannot** see anyone's financial records.

## Accounting notes

- **VAT:** filled in automatically by invoice date: 14% until 31 Dec 2026, 13% from 1 Jan 2027 (Tax Code of Tajikistan). You can change it on each invoice, or use 0 if you are not a VAT payer.
- **Reversals:** reversing an entry posts an opposite entry dated today. Reversing an invoice voids it, and reversing a payment reopens the invoice balance.
- **Period lock:** nothing dated on or before the lock date can be added, edited, deleted or reversed.
- **Two devices:** if the data was changed on another device, the app asks before saving, so newer data is never silently overwritten.

## Before real company use

Test with a second account to confirm it cannot see the first account's data. Download backups regularly, and consider Supabase's paid plan for automatic database backups. Have someone with security experience review the setup before storing sensitive company records.
