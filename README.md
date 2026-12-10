# J's Sweets: pre-order shop

Customers pre-order cookies for a pickup day and pay by bank transfer, then upload the receipt. The owner checks the receipt, sees what to bake, and hands orders over. Pickup days can't be overbooked: capacity is enforced inside PostgreSQL (`reserve_order_quota` and related functions).

Product docs, the database design and the flowcharts are in [docs/](docs/README.md).

## Prerequisites (Windows)

- Ruby 3.3 (`.ruby-version` pins **3.3.14**; 3.3.12 has a critical security fix pending, so upgrade).
- PostgreSQL 16 running on `127.0.0.1:5432`.
- **`psql` and `pg_dump` on your PATH.** Rails needs them to load and dump `db/structure.sql`. Add `C:\Program Files\PostgreSQL\16\bin` to PATH, or run this in each Git Bash session:
  `export PATH="/c/Program Files/PostgreSQL/16/bin:$PATH"`
- Google Chrome (only for the browser test).

## Setup

```sh
bundle install
bin/rails db:prepare        # creates jsweets_development / jsweets_test and loads the schema
```

The database login defaults to user `postgres` with password `postgres` (the same as the owner's other apps). If yours is different, copy `.env.example` to `.env` and set `POSTGRES_USER` / `POSTGRES_PASSWORD`. `.env` is git-ignored.

### Demo data

```sh
ADMIN_PASSWORD='choose-12-or-more-chars' bin/rails db:seed
```

This creates 4 cookies (2 seasonal), an open batch "Minggu Ini" (Saturday 144 pcs, Sunday 96 pcs), a scheduled "Spesial Natal" batch, a demo bank account, and the owner login `owner@jsweets.test`. You can run it again safely.

### Creating real admins

```sh
ADMIN_PASSWORD='a-long-password' bin/rails "admin:create[julie@example.com,Julie,owner]"
ADMIN_PASSWORD='another-long-one' bin/rails "admin:create[rina@example.com,Rina,staff]"
```

Owners can do everything. Staff can work orders, receipts, and the production and packing lists, but not settings, refunds, the menu or batches. There's no self-service password reset: the owner creates staff accounts again.

## Run

```sh
bin/dev                     # http://localhost:3000, admin at /admin
```

In development, emails are written to `tmp/mails/` instead of being sent.

## Tests and checks

```sh
bin/rails test              # models, integration, mailers
bin/rails test:system       # one end-to-end order in headless Chrome
bin/brakeman -q
bin/rubocop
```

If a test run says migrations are pending right after `db:create`, run `bin/rails db:test:prepare` once.

## Before going live: decisions to make

Before production, decide on hosting and set it up. The app ships with a Dockerfile (Ruby 3.3.14, libvips for photo resizing) and Kamal config.

- **Environment variables:** `RAILS_MASTER_KEY`, `DATABASE_URL` or `JSWEETS_DATABASE_PASSWORD`, `APP_HOST` (used for links in emails), `MAIL_FROM`, `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`.
- **Background jobs:** emails go out through Solid Queue. Run the worker (`bin/jobs`), or set `SOLID_QUEUE_IN_PUMA=true` to run it inside the web server. Without it, no emails are sent. `bin/rails db:prepare` also creates the queue, cache and cable databases.
- **Housekeeping:** unpaid orders expire, and batches open and close, at the start of each web request. On a quiet site, also run `bin/rails runner "Housekeeping.run"` every minute (cron or a Solid Queue recurring job), so deadlines are enforced even when nobody visits.
- **Backups:** take a daily `pg_dump` of the production database. Receipts and product photos live in Active Storage (`storage/` by default), so back that up too or switch to S3-compatible storage.
- **Settings:** fill in the bank accounts, WhatsApp number and pickup location at `/admin/settings` before publishing the first batch. Publishing refuses to proceed without a pickup location.
