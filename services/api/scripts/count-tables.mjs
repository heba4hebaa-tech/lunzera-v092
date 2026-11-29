import { Pool } from 'pg';
const p = new Pool({ connectionString: process.env.DB_URL, ssl: { rejectUnauthorized: false } });
const r = await p.query("SELECT count(*)::int AS c FROM information_schema.tables WHERE table_schema='public'");
console.log('TABLES_IN_DB:', r.rows[0].c);
await p.end();
