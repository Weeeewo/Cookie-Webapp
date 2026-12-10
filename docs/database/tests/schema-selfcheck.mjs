// Self-check: loads schema.sql into an in-process PostgreSQL (PGlite) and tests
// the overselling guards, reservation expiry and idempotency.
// Run:  cd docs/database/tests && npm i --no-save @electric-sql/pglite && node schema-selfcheck.mjs
// (or set PGLITE_PATH to the file URL of an installed @electric-sql/pglite entry point)
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';

const { PGlite } = await import(process.env.PGLITE_PATH ?? '@electric-sql/pglite');
const db = new PGlite();
await db.exec(readFileSync(new URL('../schema.sql', import.meta.url), 'utf8'));

const one = async (sql, p = []) => (await db.query(sql, p)).rows[0];
const ok = (name) => console.log('  ok -', name);

// Seed: a batch whose Saturday is capped at 12 dozen (144 pieces), as in the pitch.
const { id: adminId } = await one(`INSERT INTO admin_users (email, full_name, role) VALUES ('owner@example.com','Owner','owner') RETURNING id`);
const { id: choc } = await one(`INSERT INTO products (name, slug, status) VALUES ('Chocolate Chip','choc','active') RETURNING id`);
const { id: chocBox } = await one(`INSERT INTO product_variants (product_id, name, price, units_per_item) VALUES ($1,'Box of 12',120000,12) RETURNING id`, [choc]);
const { id: rv } = await one(`INSERT INTO products (name, slug, status, is_seasonal) VALUES ('Red Velvet','rv','active',true) RETURNING id`);
const { id: rvSingle } = await one(`INSERT INTO product_variants (product_id, price) VALUES ($1,15000) RETURNING id`, [rv]);
const { id: batch } = await one(`INSERT INTO preorder_batches (name, slug, status, opens_at, closes_at, created_by)
  VALUES ('Week 51','week-51','open', now() - interval '1 day', now() + interval '3 days', $1) RETURNING id`, [adminId]);
const { id: sat } = await one(`INSERT INTO fulfillment_dates (batch_id, fulfill_date, capacity_units) VALUES ($1, current_date + 4, 144) RETURNING id`, [batch]);
const { id: bpChoc } = await one(`INSERT INTO batch_products (batch_id, product_variant_id) VALUES ($1,$2) RETURNING id`, [batch, chocBox]);
const { id: bpRv } = await one(`INSERT INTO batch_products (batch_id, product_variant_id, quota_qty) VALUES ($1,$2,3) RETURNING id`, [batch, rvSingle]);
const { id: cust } = await one(`INSERT INTO customers (full_name, phone) VALUES ('Sarah','+6281200000001') RETURNING id`);

// Same steps the checkout API takes, in one transaction: insert order + items, then reserve.
async function placeOrder(items, dueInMinutes = 30) {
  return db.transaction(async (tx) => {
    const subtotal = items.reduce((s, i) => s + i.price * i.qty, 0);
    const o = (await tx.query(`INSERT INTO orders (customer_id, batch_id, fulfillment_date_id, customer_name, customer_phone,
        subtotal_amount, total_amount, payment_due_at)
      VALUES ($1,$2,$3,'Sarah','+6281200000001',$4,$4, now() + ($5 || ' minutes')::interval) RETURNING id, order_number, public_token`,
      [cust, batch, sat, subtotal, String(dueInMinutes)])).rows[0];
    for (const i of items) {
      await tx.query(`INSERT INTO order_items (order_id, batch_product_id, product_id, product_variant_id, product_name, variant_name,
          unit_price, quantity, units_per_item, line_total) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)`,
        [o.id, i.bp, i.product, i.variant, i.name, i.vname, i.price, i.qty, i.units, i.price * i.qty]);
    }
    await tx.query(`SELECT reserve_order_quota($1)`, [o.id]);
    return o;
  });
}
const chocItem = (qty) => ({ bp: bpChoc, product: choc, variant: chocBox, name: 'Chocolate Chip', vname: 'Box of 12', price: 120000, qty, units: 12 });
const rvItem = (qty) => ({ bp: bpRv, product: rv, variant: rvSingle, name: 'Red Velvet', vname: 'Standard', price: 15000, qty, units: 1 });
const date = () => one(`SELECT reserved_units, sold_units, capacity_units - reserved_units - sold_units AS remaining FROM fulfillment_dates WHERE id=$1`, [sat]);
const rejects = (p, re) => assert.rejects(p, (e) => re.test(e.message));

console.log('schema self-check');

const a = await placeOrder([chocItem(10)]);
assert.match(a.order_number, /^PO-\d{6}$/);
assert.equal(a.public_token.length, 64);
assert.deepEqual(await date(), { reserved_units: 120, sold_units: 0, remaining: 24 });
ok('order A reserves 10 boxes = 120 pieces; number + tracking token generated');

await rejects(placeOrder([chocItem(3)]), /DATE_SOLD_OUT/);
assert.equal((await date()).remaining, 24);
assert.equal((await one(`SELECT count(*)::int n FROM orders`)).n, 1);
ok('order B (36 pieces) rejected when only 24 remain; nothing left behind');

const c = await placeOrder([chocItem(2)]);
assert.equal((await date()).remaining, 0);
assert.equal((await one(`SELECT is_orderable FROM v_fulfillment_date_availability WHERE fulfillment_date_id=$1`, [sat])).is_orderable, false);
ok('order C fills the date; date is no longer orderable (disappears for customers)');

await db.query(`UPDATE orders SET status='paid' WHERE id=$1`, [a.id]);
await db.query(`SELECT mark_order_quota_sold($1)`, [a.id]);
await db.query(`SELECT mark_order_quota_sold($1)`, [a.id]);
assert.deepEqual(await date(), { reserved_units: 24, sold_units: 120, remaining: 0 });
ok('payment moves A from reserved to sold; a retried webhook changes nothing');

await db.query(`UPDATE orders SET payment_due_at = now() - interval '1 minute' WHERE id=$1`, [c.id]);
assert.equal((await one(`SELECT expire_unpaid_orders() AS n`)).n, 1);
assert.equal((await one(`SELECT expire_unpaid_orders() AS n`)).n, 0);
assert.equal((await one(`SELECT status, quota_state FROM orders WHERE id=$1`, [c.id])).status, 'cancelled');
assert.deepEqual(await date(), { reserved_units: 0, sold_units: 120, remaining: 24 });
assert.equal((await one(`SELECT count(*)::int n FROM order_status_history WHERE order_id=$1`, [c.id])).n, 1);
ok('unpaid C expires: cancelled, history row written, 24 pieces released; rerun is a no-op');

await rejects(db.query(`UPDATE fulfillment_dates SET sold_units = 200 WHERE id=$1`, [sat]), /chk_fd_no_oversell/);
await rejects(db.query(`UPDATE fulfillment_dates SET capacity_units = 100 WHERE id=$1`, [sat]), /chk_fd_no_oversell/);
ok('CHECK constraint blocks overselling and lowering capacity below what is sold');

await rejects(placeOrder([chocItem(1), rvItem(4)]), /ITEM_SOLD_OUT/);
assert.equal((await date()).remaining, 24);
const d = await placeOrder([rvItem(3)]);
await rejects(placeOrder([rvItem(1)]), /ITEM_SOLD_OUT/);
ok('per-item quota (3 Red Velvet) enforced; a failed mixed order rolls back its date hold');

await db.query(`SELECT release_order_quota($1)`, [a.id]);
await db.query(`SELECT release_order_quota($1)`, [a.id]);
assert.deepEqual(await date(), { reserved_units: 3, sold_units: 0, remaining: 141 });
ok('cancelling paid A releases its sold pieces exactly once');

assert.equal((await db.query(`SELECT * FROM v_quota_drift`)).rows.length, 0);
ok('counters match order totals (v_quota_drift is empty)');

const prod = await one(`SELECT qty_awaiting_payment FROM v_production_list WHERE product_variant_id=$1`, [rvSingle]);
assert.equal(Number(prod.qty_awaiting_payment), 3);
ok('production list shows D awaiting payment');

const before = await one(`SELECT updated_at FROM products WHERE id=$1`, [choc]);
await db.exec(`SELECT pg_sleep(0.01)`);
await db.query(`UPDATE products SET name='Choc Chip' WHERE id=$1`, [choc]);
assert.ok((await one(`SELECT updated_at FROM products WHERE id=$1`, [choc])).updated_at > before.updated_at);
assert.equal((await one(`SELECT product_name FROM order_items WHERE order_id=$1`, [a.id])).product_name, 'Chocolate Chip');
ok('updated_at trigger fires; renaming a product does not change old order items');

void d;
console.log('all checks passed');
