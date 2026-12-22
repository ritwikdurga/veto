# Veto

For groups that can't agree on where to eat, what to watch or what to do. Everyone secretly crosses out what they don't want, and Veto shows what nobody hates.

- **Share a link:** each person votes on their own phone. No sign-up, no names.
- **Pass one phone:** works without a database.

## Set up

1. In a Supabase project, open **SQL Editor**, paste `supabase.sql` and run it.
2. Put the project URL and **publishable** (or legacy `anon`) key in `config.js`. Never use a secret or `service_role` key.
3. Serve the folder as a static site, for example with GitHub Pages.

Without those values, only the pass-one-phone mode is shown.

## Privacy

The tables are not readable from the browser. The database functions return how many people voted and what survived, never who crossed out what. Whoever owns the database can still see the rows. Decisions older than 7 days are deleted the next time someone creates one. With only two voters, you can work out the other person's answer.
