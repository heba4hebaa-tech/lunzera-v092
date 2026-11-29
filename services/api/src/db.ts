import { Pool } from 'pg';
import { config } from './config';

export const pool = new Pool({
  connectionString: config.databaseUrl,
  max: 10,
  idleTimeoutMillis: 30_000,
  connectionTimeoutMillis: 5_000,
  // Neon and most managed Postgres require TLS in production.
  // PG_SSL_REJECT_UNAUTHORIZED=false is available for providers whose chain
  // is not verifiable against the default Node CA bundle.
  ssl: config.nodeEnv === 'production'
    ? { rejectUnauthorized: process.env.PG_SSL_REJECT_UNAUTHORIZED !== 'false' }
    : undefined
});

pool.on('error', (error) => {
  console.error('Unexpected PostgreSQL pool error:', error.message);
});
