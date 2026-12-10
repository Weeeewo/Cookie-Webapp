// Generates data-dictionary.md from schema.dbml (tables, columns, constraints, enums)
// plus the hand-written business rules below. Edit BUSINESS_RULES here, not the .md.
// Run: cd docs/database/tools && npm i --no-save @dbml/core && node dbml-to-dictionary.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { Parser } = require(process.env.DBML_CORE_PATH ?? '@dbml/core');
const dir = new URL('../', import.meta.url);
const schema = new Parser().parse(readFileSync(new URL('schema.dbml', dir), 'utf8'), 'dbmlv2').schemas[0];

const BUSINESS_RULES = `
## Business rules (cross-table)

| ID | Rule | Enforced by |
|---|---|---|
| BR-01 | Money is \`bigint\` whole rupiah (IDR has no minor unit in practice). Never floats. | Column types |
| BR-02 | \`orders.total_amount = subtotal_amount - discount_amount + delivery_fee\`; \`order_items.line_total = unit_price * quantity\`. | CHECK \`chk_order_total\`, \`chk_item_total\` |
| BR-03 | Order items copy product name, variant name, price and units_per_item at checkout; later edits never change old orders. | \`order_items\` snapshot columns |
| BR-04 | Prices are recomputed on the server from \`batch_products.price_override\` or \`product_variants.price\`; the browser's price is ignored. | API |
| BR-05 | Remaining on a date = \`capacity_units - reserved_units - sold_units\`. A date with remaining below the smallest item, past its cutoff, or in a batch that is not \`open\` is hidden from customers. | \`v_fulfillment_date_availability\` |
| BR-06 | Units an order uses = sum of \`quantity * units_per_item\` over its items. | \`reserve_order_quota()\` |
| BR-07 | Quota changes only through \`reserve_order_quota\`, \`mark_order_quota_sold\`, \`release_order_quota\`. Each is idempotent via \`orders.quota_state\`. | Functions in schema.sql |
| BR-08 | \`reserved + sold\` can never exceed capacity/quota, even if application code is wrong. | CHECK \`chk_fd_no_oversell\`, \`chk_bp_no_oversell\` |
| BR-09 | Unpaid orders are cancelled when \`payment_due_at\` passes, unless a transfer proof is awaiting review. Default window: 30 min gateway, 24 h manual transfer (settings). | \`expire_unpaid_orders()\` every minute |
| BR-10 | Carts never hold stock. Stock is held only from Place order until payment or expiry. | Design |
| BR-11 | Orders are never deleted; they are cancelled. Products, batches, customers are soft-deleted (\`deleted_at\`). | No DELETE grants on orders (app role) |
| BR-12 | Amount owed = \`total_amount - amount_paid\`. \`amount_refunded <= amount_paid\`. | CHECK \`chk_order_paid\` |
| BR-13 | Every order status change writes one \`order_status_history\` row; only the transitions in flowcharts/05 are allowed. | API (+ history) |
| BR-14 | Phones are stored E.164 (\`+62...\`), emails and promo codes upper/lower-cased as noted. Customers are matched by phone first, then email. | API + CHECKs |
| BR-15 | Webhooks are processed once: \`payment_events (provider, provider_event_id)\` is unique. | Unique index |
| BR-16 | Payment proofs and refund bank details are private: signed URLs, owner/staff only. | Storage policy + RBAC |
| BR-17 | Notifications are queued in the same transaction as the event (outbox) and de-duplicated by \`dedupe_key\`. | Unique index |
| BR-18 | Bilingual text: \`<col>\` is Indonesian (default), \`<col>_en\` is English and falls back to \`<col>\` when empty. | App |
`;

const def = (f) => (f.dbdefault ? (f.dbdefault.type === 'expression' ? `\`${f.dbdefault.value}\`` : `${f.dbdefault.value}`) : '');
const esc = (s) => String(s ?? '').replace(/\|/g, '\\|').replace(/\n/g, ' ');
const fkOf = new Map(schema.refs.map((r) => {
  const many = r.endpoints.find((e) => e.relation === '*');
  const one = r.endpoints.find((e) => e.relation === '1');
  return [`${many.tableName}.${many.fieldNames[0]}`, `${one.tableName}.${one.fieldNames[0]}`];
}));

const out = [
  '# Data dictionary',
  '',
  '> Generated from `schema.dbml` by `tools/dbml-to-dictionary.mjs`. Do not edit by hand.',
  '> Phase tags (MVP / P1 / P2) say which release first uses a table; see `../prd/PRD.md`.',
  '',
  `${schema.tables.length} tables, ${schema.enums.length} enums, ${schema.refs.length} foreign keys.`,
  BUSINESS_RULES,
  '## Tables by domain',
  '',
];
for (const g of schema.tableGroups) {
  out.push(`- **${g.name}**: ${g.tables.map((t) => `[${t.name}](#${t.name})`).join(', ')}`);
}
for (const g of schema.tableGroups) {
  out.push('', `## Domain: ${g.name}`);
  for (const ref of g.tables) {
    const t = schema.tables.find((x) => x.name === ref.name);
    out.push('', `### ${t.name}`, '', esc(t.note), '', '| Column | Type | Null | Default | Key | Description |', '|---|---|---|---|---|---|');
    for (const f of t.fields) {
      const key = [f.pk && 'PK', f.unique && !f.pk && 'UNIQUE', fkOf.has(`${t.name}.${f.name}`) && `FK → ${fkOf.get(`${t.name}.${f.name}`)}`].filter(Boolean).join(', ');
      const checks = (f.checks ?? []).map((c) => `check: \`${c.expression}\``).join('; ');
      out.push(`| ${f.name} | ${f.type.type_name} | ${f.not_null || f.pk ? 'no' : 'yes'} | ${esc(def(f))} | ${key} | ${esc([f.note, checks].filter(Boolean).join(' · '))} |`);
    }
    const extras = [
      ...(t.checks ?? []).map((c) => `- Check \`${c.name}\`: \`${c.expression}\``),
      ...t.indexes.map((i) => `- ${i.unique ? 'Unique index' : 'Index'} \`${i.name}\`: (${i.columns.map((c) => c.value).join(', ')})`),
    ];
    if (extras.length) out.push('', ...extras);
  }
}
out.push('', '## Enums', '');
for (const e of schema.enums) {
  out.push(`- **${e.name}**: ${e.values.map((v) => `\`${v.name}\`${v.note ? ` (${esc(v.note)})` : ''}`).join(', ')}`);
}
writeFileSync(new URL('data-dictionary.md', dir), out.join('\n') + '\n');
console.log('data-dictionary.md written');
