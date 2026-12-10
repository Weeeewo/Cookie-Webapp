// Generates erd.mmd (all tables) and erd-mvp.mmd (tables whose Note starts with "MVP")
// from schema.dbml, so the ERD can never drift from the schema.
// Run: cd docs/database/tools && npm i --no-save @dbml/core && node dbml-to-mermaid.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { Parser } = require(process.env.DBML_CORE_PATH ?? '@dbml/core');
const dir = new URL('../', import.meta.url);
const schema = new Parser().parse(readFileSync(new URL('schema.dbml', dir), 'utf8'), 'dbmlv2').schemas[0];

// Mermaid attribute types allow only word characters
const typeOf = (f) => f.type.type_name.replace(/\(.*\)/, '').replace(/\[\]$/, '_array').replace(/\s+/g, '_');
const MVP_EXTRA = new Set(['cart_items']); // child table with no note of its own

function render(tables, title) {
  const names = new Set(tables.map((t) => t.name));
  const fkCols = new Set(schema.refs.flatMap((r) => r.endpoints.filter((e) => e.relation === '*').map((e) => `${e.tableName}.${e.fieldNames[0]}`)));
  const out = [`---\ntitle: "${title}"\n---`, 'erDiagram'];
  for (const t of tables) {
    out.push(`  ${t.name} {`);
    for (const f of t.fields) {
      const keys = [f.pk && 'PK', fkCols.has(`${t.name}.${f.name}`) && 'FK', f.unique && !f.pk && 'UK'].filter(Boolean).join(', ');
      out.push(`    ${typeOf(f)} ${f.name}${keys ? ' ' + keys : ''}`);
    }
    out.push('  }');
  }
  for (const r of schema.refs) {
    const one = r.endpoints.find((e) => e.relation === '1');
    const many = r.endpoints.find((e) => e.relation === '*');
    if (!names.has(one.tableName) || !names.has(many.tableName)) continue;
    const fk = schema.tables.find((t) => t.name === many.tableName).fields.find((f) => f.name === many.fieldNames[0]);
    const parentSide = fk.not_null ? '||' : '|o';                 // required vs optional parent
    const childSide = fk.unique ? 'o|' : 'o{';                    // unique FK = one-to-one
    out.push(`  ${one.tableName} ${parentSide}--${childSide} ${many.tableName} : "${many.fieldNames[0]}"`);
  }
  return out.join('\n') + '\n';
}

const isMvp = (t) => /^MVP/.test(t.note ?? '') || MVP_EXTRA.has(t.name);
writeFileSync(new URL('erd.mmd', dir), render(schema.tables, `Pre-order app: full ERD (${schema.tables.length} tables)`));
const mvp = schema.tables.filter(isMvp);
writeFileSync(new URL('erd-mvp.mmd', dir), render(mvp, `Pre-order app: MVP ERD (${mvp.length} tables)`));
console.log(`erd.mmd: ${schema.tables.length} tables, ${schema.refs.length} relationships; erd-mvp.mmd: ${mvp.length} tables`);
