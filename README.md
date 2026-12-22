# Veto

For friends who can't agree on what to eat, do, watch or where to travel. Everyone secretly crosses out what they don't want, and the group goes with what's left.

- **Everyone on their own phone:** send the link on WhatsApp or let people scan the QR code. No sign-up, no names. The result shows when everyone has answered.
- **Pass one phone:** works without a database.
- **Say what you need in secret:** veg, Jain, halal, easy on the pocket, not too far, or type your own. The result shows the need, never who asked.

## Set up

1. In a Supabase project, open **SQL Editor**, paste `supabase.sql` and run it.
2. Put the project URL and **publishable** (or legacy `anon`) key in `config.js`. Never use a secret or `service_role` key.
3. Serve the folder as a static site, for example with GitHub Pages.

Without those values, only the pass-one-phone mode is shown.

## Privacy

The hosted site counts page views with Cloudflare Web Analytics, which sets no cookies. Vote codes are removed from the address before anything is sent. If you host your own copy, replace the token at the end of `index.html` or delete that line.

The tables are not readable from the browser. The database functions return how many people answered, what survived and which needs came up, never who said what. Whoever owns the database can still see the rows. Decisions older than 7 days are deleted the next time someone makes a new one. In a very small group, people can still guess.

QR codes use [qrcode-generator](https://github.com/kazuhikoarase/qrcode-generator) by Kazuhiko Arase (MIT), included as `qr.js`.
