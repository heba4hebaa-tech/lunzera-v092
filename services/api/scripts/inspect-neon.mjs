import { Pool } from 'pg';
const p = new Pool({ connectionString: process.env.DATABASE_URL, ssl: { rejectUnauthorized: false } });
const r = await p.query("SELECT table_name FROM information_schema.tables WHERE table_schema='public' ORDER BY table_name");
console.log('TABLES:', r.rows.map(x => x.table_name).join(', ') || '(none)');
for (const t of r.rows.map(x => x.table_name)) {
  if (['users', 'user_roles', 'schema_migrations'].includes(t)) {
    const c = await p.query('SELECT column_name, data_type FROM information_schema.columns WHERE table_name=$1 ORDER BY ordinal_position', [t]);
    console.log(t.toUpperCase() + ':', c.rows.map(x => x.column_name + ':' + x.data_type).join(', '));
  }
}
await p.end();
