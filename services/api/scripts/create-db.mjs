import { Pool } from 'pg';
const url = process.env.DATABASE_URL;
const admin = new Pool({ connectionString: url, ssl: { rejectUnauthorized: false } });
try {
  await admin.query('CREATE DATABASE lunzera_v092');
  console.log('CREATED database lunzera_v092');
} catch (e) {
  if (e.code === '42P04') console.log('ALREADY EXISTS: lunzera_v092');
  else { console.error('FAILED:', e.message); process.exitCode = 1; }
}
await admin.end();
