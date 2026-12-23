# J's Sweets: pre-order shop

Customers pre-order cookies for a pickup day and pay by bank transfer, then upload the receipt. The owner checks the receipt, sees what to bake, and hands orders over. Pickup days can't be overbooked: `Order#reserve_quota!` takes the units in one locked step, and the database refuses to go over capacity.

Product docs, the database design and the flowcharts are in [docs/](docs/README.md).

## Prerequisites (Windows)

- Ruby 3.3 (`.ruby-version` pins **3.3.14**; 3.3.12 has a critical security fix pending, so upgrade).
- Google Chrome (only for the browser test).

## Setup

```sh
bundle install
bin/rails db:prepare        # creates the SQLite database in storage/ and adds the demo data
```

The database is SQLite, so there's no server to install: it's the file `storage/development.sqlite3` (git-ignored). To start over, stop the app and run `bin/rails db:reset`.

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

- **Environment variables:** `RAILS_MASTER_KEY`, `APP_HOST` (used for links in emails), `MAIL_FROM`, `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD`.
- **Hosting:** the databases are files in `storage/`, so the host needs a persistent disk and the app must run on one server. Hosts that wipe the disk on each deploy would delete every order. The Kamal config already mounts `storage/` as a volume.
- **Background jobs:** emails go out through Solid Queue. Run the worker (`bin/jobs`), or set `SOLID_QUEUE_IN_PUMA=true` to run it inside the web server. Without it, no emails are sent. `bin/rails db:prepare` also creates the queue, cache and cable databases.
- **Housekeeping:** unpaid orders expire, and batches open and close, at the start of each web request. On a quiet site, also run `bin/rails runner "Housekeeping.run"` every minute (cron or a Solid Queue recurring job), so deadlines are enforced even when nobody visits.
- **Backups:** every day, run `sqlite3 storage/production.sqlite3 ".backup 'backup.sqlite3'"` and copy the result off the server. Don't copy the live file directly, because recent orders may still be in its `-wal` file. Receipts and product photos are also in `storage/`, so back those up too.
- **Settings:** fill in the bank accounts, WhatsApp number and pickup location at `/admin/settings` before publishing the first batch. Publishing refuses to proceed without a pickup location.
