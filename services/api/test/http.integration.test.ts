import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import type { Server } from 'node:http';
import bcrypt from 'bcryptjs';

const databaseUrl = process.env.TEST_DATABASE_URL;
const enabled = Boolean(databaseUrl);
let server: Server | undefined;
let baseUrl = '';
let pool: typeof import('../src/db').pool;
let signAccessToken: typeof import('../src/auth').signAccessToken;
let adminId = '';
const adminPassword = 'Integration-password-123!';
let adminEmail = '';
let customerA = '';
let customerB = '';
let orderId = '';

if (enabled) {
  process.env.DATABASE_URL = databaseUrl!;
  process.env.NODE_ENV = 'test';
  process.env.JWT_SECRET = process.env.JWT_SECRET || 'lunzera-test-secret-at-least-32-characters-long';
  process.env.CORS_ORIGIN = 'http://localhost:3000';
}

before(async () => {
  if (!enabled) return;
  const [{ createApp }, db, auth] = await Promise.all([
    import('../src/app'), import('../src/db'), import('../src/auth')
  ]);
  pool = db.pool;
  signAccessToken = auth.signAccessToken;
  const app = createApp();
  server = app.listen(0);
  await new Promise<void>((resolve) => server!.once('listening', resolve));
  const address = server!.address();
  assert.ok(address && typeof address === 'object');
  baseUrl = `http://127.0.0.1:${address.port}`;

  const suffix = `${Date.now()}-${Math.random().toString(16).slice(2)}`;
  const a = await pool.query(`INSERT INTO users(full_name,email,user_type) VALUES($1,$2,'customer') RETURNING id`, [`Integration A ${suffix}`, `integration-a-${suffix}@example.test`]);
  const b = await pool.query(`INSERT INTO users(full_name,email,user_type) VALUES($1,$2,'customer') RETURNING id`, [`Integration B ${suffix}`, `integration-b-${suffix}@example.test`]);
  adminEmail = `integration-admin-${suffix}@example.test`;
  const passwordHash = await bcrypt.hash(adminPassword, 4);
  const admin = await pool.query(`INSERT INTO users(full_name,email,password_hash,user_type) VALUES($1,$2,$3,'admin') RETURNING id`, [`Integration Admin ${suffix}`, adminEmail, passwordHash]);
  adminId = admin.rows[0].id;
  customerA = a.rows[0].id;
  customerB = b.rows[0].id;
  const order = await pool.query(`INSERT INTO orders(customer_id,status,subtotal_lyd,total_lyd) VALUES($1,'pending',25,25) RETURNING id`, [customerA]);
  orderId = order.rows[0].id;
});

after(async () => {
  if (enabled && pool) {
    if (orderId) await pool.query('DELETE FROM orders WHERE id=$1', [orderId]);
    await pool.query(`DELETE FROM design_settings WHERE scope='customer'`);
    if (adminId) {
      await pool.query('DELETE FROM audit_logs WHERE actor_user_id=$1', [adminId]);
      await pool.query('DELETE FROM design_settings WHERE updated_by=$1 OR published_by=$1', [adminId]);
    }
    if (customerA || customerB || adminId) await pool.query('DELETE FROM users WHERE id = ANY($1::uuid[])', [[customerA, customerB, adminId].filter(Boolean)]);
    await pool.end();
  }
  if (server) await new Promise<void>((resolve, reject) => server!.close((error) => error ? reject(error) : resolve()));
});

test('protected customer endpoints reject missing bearer token', { skip: !enabled }, async () => {
  const response = await fetch(`${baseUrl}/api/orders/my`);
  assert.equal(response.status, 401);
  const body = await response.json() as { success: boolean };
  assert.equal(body.success, false);
});

test('admin can update login email and password after confirming the current password', { skip: !enabled }, async () => {
  const token = signAccessToken({ id: adminId, userType: 'admin' });
  const denied = await fetch(`${baseUrl}/api/auth/me`, {
    method: 'PATCH',
    headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ currentPassword: 'wrong-current-password', email: 'changed@example.test' })
  });
  assert.equal(denied.status, 401);

  const newEmail = adminEmail.replace('@', '-changed@');
  const newPassword = 'Integration-new-password-456!';
  const changed = await fetch(`${baseUrl}/api/auth/me`, {
    method: 'PATCH',
    headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ currentPassword: adminPassword, email: newEmail, password: newPassword })
  });
  assert.equal(changed.status, 200);
  const changedBody = await changed.json() as { token: string; user: { email: string } };
  assert.equal(changedBody.user.email, newEmail);

  const oldLogin = await fetch(`${baseUrl}/api/auth/login`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ identifier: adminEmail, password: adminPassword })
  });
  assert.equal(oldLogin.status, 401);

  const newLogin = await fetch(`${baseUrl}/api/auth/login`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ identifier: newEmail, password: newPassword })
  });
  assert.equal(newLogin.status, 200);
});

test('customer cannot read another customer order details', { skip: !enabled }, async () => {
  const token = signAccessToken({ id: customerB, userType: 'customer' });
  const response = await fetch(`${baseUrl}/api/orders/my/${orderId}`, { headers: { authorization: `Bearer ${token}` } });
  assert.equal(response.status, 404);
});

test('customer cannot track another customer order', { skip: !enabled }, async () => {
  const token = signAccessToken({ id: customerB, userType: 'customer' });
  const response = await fetch(`${baseUrl}/api/orders/${orderId}/tracking`, { headers: { authorization: `Bearer ${token}` } });
  assert.equal(response.status, 403);
});

test('owner can read own order details', { skip: !enabled }, async () => {
  const token = signAccessToken({ id: customerA, userType: 'customer' });
  const response = await fetch(`${baseUrl}/api/orders/my/${orderId}`, { headers: { authorization: `Bearer ${token}` } });
  assert.equal(response.status, 200);
  const body = await response.json() as { success: boolean; order: { id: string; status: string } };
  assert.equal(body.success, true);
  assert.equal(body.order.id, orderId);
  assert.equal(body.order.status, 'pending');
});


test('design drafts are private and only published settings reach public clients', { skip: !enabled }, async () => {
  const token = signAccessToken({ id: adminId, userType: 'admin' });
  const config = { template:'gold_luxe', colors:{primary:'#D4AF37',secondary:'#8B45C5',background:'#0F0F14',text:'#F8F8F8'}, customTemplates:[] };
  const save = await fetch(`${baseUrl}/api/admin/design-settings/customer/draft`, { method:'PUT', headers:{authorization:`Bearer ${token}`,'content-type':'application/json'}, body:JSON.stringify(config) });
  assert.equal(save.status,200);
  const before = await fetch(`${baseUrl}/api/design-settings`);
  const beforeBody = await before.json() as {settings:Array<{scope:string;config:any}>};
  const current = beforeBody.settings.find(x=>x.scope==='customer');
  assert.notDeepEqual(current?.config,config);
  const publish = await fetch(`${baseUrl}/api/admin/design-settings/customer/publish`, {method:'POST',headers:{authorization:`Bearer ${token}`,'content-type':'application/json'},body:'{}'});
  assert.equal(publish.status,200);
  const after = await fetch(`${baseUrl}/api/design-settings`);
  const afterBody = await after.json() as {settings:Array<{scope:string;config:any}>};
  assert.deepEqual(afterBody.settings.find(x=>x.scope==='customer')?.config,config);
});

test('staff cannot publish global design settings', { skip: !enabled }, async () => {
  const staff = await pool.query(`INSERT INTO users(full_name,email,user_type) VALUES('Integration Staff',$1,'staff') RETURNING id`, [`staff-${Date.now()}@example.test`]);
  const token = signAccessToken({ id: staff.rows[0].id, userType: 'staff' });
  const response = await fetch(`${baseUrl}/api/admin/design-settings/global/publish`, {method:'POST',headers:{authorization:`Bearer ${token}`,'content-type':'application/json'},body:'{}'});
  assert.equal(response.status,403);
  await pool.query('DELETE FROM users WHERE id=$1',[staff.rows[0].id]);
});


test('liveness and readiness expose request correlation ids', { skip: !enabled }, async () => {
  const live = await fetch(`${baseUrl}/api/live`);
  assert.equal(live.status, 200);
  assert.ok(live.headers.get('x-request-id'));
  const liveBody = await live.json() as { status: string };
  assert.equal(liveBody.status, 'alive');
  const ready = await fetch(`${baseUrl}/api/ready`);
  assert.equal(ready.status, 200);
  assert.ok(ready.headers.get('x-request-id'));
});

test('CRM loyalty adjustment is idempotent and rejects key reuse with different payload', { skip: !enabled }, async () => {
  const token = signAccessToken({ id: adminId, userType: 'admin' });
  const url = `${baseUrl}/api/admin/crm/customers/${customerA}/loyalty/adjust`;
  const headers = { authorization: `Bearer ${token}`, 'content-type': 'application/json', 'x-idempotency-key': `integration-${Date.now()}` };
  const body = JSON.stringify({ points: 25, reason: 'integration test credit' });
  const first = await fetch(url, { method: 'POST', headers, body });
  assert.equal(first.status, 200);
  const firstBody = await first.json() as { balancePoints: number; duplicate: boolean };
  assert.equal(firstBody.balancePoints, 25);
  assert.equal(firstBody.duplicate, false);

  const replay = await fetch(url, { method: 'POST', headers, body });
  assert.equal(replay.status, 200);
  const replayBody = await replay.json() as { balancePoints: number; duplicate: boolean };
  assert.equal(replayBody.balancePoints, 25);
  assert.equal(replayBody.duplicate, true);

  const conflict = await fetch(url, { method: 'POST', headers, body: JSON.stringify({ points: 40, reason: 'different operation' }) });
  assert.equal(conflict.status, 409);
  const balance = await pool.query('SELECT balance_points FROM customer_loyalty_accounts WHERE customer_id=$1', [customerA]);
  assert.equal(Number(balance.rows[0].balance_points), 25);
});

test('CRM loyalty adjustment requires an idempotency key', { skip: !enabled }, async () => {
  const token = signAccessToken({ id: adminId, userType: 'admin' });
  const response = await fetch(`${baseUrl}/api/admin/crm/customers/${customerA}/loyalty/adjust`, {
    method: 'POST',
    headers: { authorization: `Bearer ${token}`, 'content-type': 'application/json' },
    body: JSON.stringify({ points: 1, reason: 'missing key test' })
  });
  assert.equal(response.status, 400);
});
