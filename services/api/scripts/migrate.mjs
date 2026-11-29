#!/usr/bin/env node
/**
 * Applies every file in database/*.sql to the database referenced by
 * DATABASE_URL, in filename order, recording what already ran.
 *
 * Usage:
 *   DATABASE_URL="postgresql://..." node scripts/migrate.mjs
 *
 * Safe to re-run: already-applied migrations are skipped.
 */
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Pool } from 'pg';

const here = dirname(fileURLToPath(import.meta.url));
const migrationsDir = resolve(here, '..', '..', '..', 'database');

const url = process.env.DATABASE_URL;
if (!url) {
  console.error('DATABASE_URL is required.');
  process.exit(1);
}

const files = readdirSync(migrationsDir)
  .filter((f) => f.endsWith('.sql'))
  .sort();

if (!files.length) {
  console.error(`No .sql migrations found in ${migrationsDir}`);
  process.exit(1);
}

const pool = new Pool({
  connectionString: url,
  ssl: url.includes('sslmode=disable') || process.env.NODE_ENV !== 'production'
    ? undefined
    : { rejectUnauthorized: process.env.PG_SSL_REJECT_UNAUTHORIZED !== 'false' },
});

try {
  await pool.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
    filename TEXT PRIMARY KEY,
    applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
  )`);

  const { rows } = await pool.query('SELECT filename FROM schema_migrations');
  const done = new Set(rows.map((r) => r.filename));

  let applied = 0;
  for (const file of files) {
    if (done.has(file)) {
      console.log(`skip   ${file}`);
      continue;
    }
    const sql = readFileSync(join(migrationsDir, file), 'utf8');
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      await client.query(sql);
      await client.query('INSERT INTO schema_migrations(filename) VALUES($1)', [file]);
      await client.query('COMMIT');
      console.log(`apply  ${file}`);
      applied += 1;
    } catch (error) {
      await client.query('ROLLBACK');
      console.error(`FAILED ${file}: ${error.message}`);
      console.error('Stopping. Fix the failing migration and re-run this script.');
      process.exitCode = 1;
      break;
    } finally {
      client.release();
    }
  }

  console.log(`Done. ${applied} newly applied, ${files.length - applied} already present.`);
} finally {
  await pool.end();
}
