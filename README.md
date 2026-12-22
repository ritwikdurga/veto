# Kuch Bhi

For friends who say "kuch bhi" and then reject everything. Everyone secretly says nahi to what they don't want to eat, watch, do or visit, and the group goes with what's left.

- **Send a link on WhatsApp:** each person answers on their own phone. No sign-up, no names.
- **Pass one phone:** works without a database.
- **Say what you need in secret:** veg, Jain, halal, easy on the pocket, not too far. The result shows the need, never who asked.

## Set up

1. In a Supabase project, open **SQL Editor**, paste `supabase.sql` and run it.
2. Put the project URL and **publishable** (or legacy `anon`) key in `config.js`. Never use a secret or `service_role` key.
3. Serve the folder as a static site, for example with GitHub Pages.

Without those values, only the pass-one-phone mode is shown.

## Privacy

The tables are not readable from the browser. The database functions return how many people answered, what survived and which needs came up, never who said what. Whoever owns the database can still see the rows. Decisions older than 7 days are deleted the next time someone makes a new one. In a very small group, people can still guess.
