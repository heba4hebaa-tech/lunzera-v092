import { Router } from 'express';
import type { PoolClient } from 'pg';
import { z } from 'zod';
import { pool } from './db';
import { requireAuth, requireAdmin } from './auth';

const router = Router();
const uuid = z.string().uuid();

async function conversationExists(id: string) {
  const result = await pool.query('SELECT id FROM social_conversations WHERE id=$1', [id]);
  return Boolean(result.rowCount);
}

router.get('/admin/social/agents', requireAuth, requireAdmin, async (_req, res, next) => {
  try {
    const result = await pool.query(
      `SELECT id, full_name AS name, user_type AS "userType"
       FROM users WHERE is_active=TRUE AND user_type IN ('admin','staff') ORDER BY full_name`
    );
    return res.json({ success: true, agents: result.rows });
  } catch (error) { return next(error); }
});

router.patch('/admin/social/conversations/:id/assignment', requireAuth, requireAdmin, async (req, res, next) => {
  const id = uuid.safeParse(req.params.id);
  const body = z.object({ assignedToUserId: uuid.nullable() }).safeParse(req.body);
  if (!id.success || !body.success) return res.status(400).json({ success: false, message: 'بيانات التعيين غير صحيحة.' });
  let client: PoolClient | null = null;
  try {
    client = await pool.connect();
    await client.query('BEGIN');
    const current = await client.query('SELECT id,assigned_to_user_id FROM social_conversations WHERE id=$1 FOR UPDATE', [id.data]);
    if (!current.rowCount) { await client.query('ROLLBACK'); return res.status(404).json({ success: false, message: 'المحادثة غير موجودة.' }); }
    if (body.data.assignedToUserId) {
      const agent = await client.query("SELECT id FROM users WHERE id=$1 AND is_active=TRUE AND user_type IN ('admin','staff')", [body.data.assignedToUserId]);
      if (!agent.rowCount) { await client.query('ROLLBACK'); return res.status(400).json({ success: false, message: 'الموظف المحدد غير نشط أو لا يملك صلاحية خدمة العملاء.' }); }
    }
    await client.query('UPDATE social_conversations SET assigned_to_user_id=$2,updated_at=NOW() WHERE id=$1', [id.data, body.data.assignedToUserId]);
    await client.query('INSERT INTO social_conversation_assignments(conversation_id,assigned_to_user_id,assigned_by_user_id) VALUES($1,$2,$3)', [id.data, body.data.assignedToUserId, req.authUser!.id]);
    await client.query("INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,details) VALUES($1,'social.conversation_assigned','social_conversation',$2,$3)", [req.authUser!.id, id.data, JSON.stringify({ assignedToUserId: body.data.assignedToUserId })]);
    await client.query('COMMIT');
    return res.json({ success: true, assignedToUserId: body.data.assignedToUserId });
  } catch (error) { if (client) await client.query('ROLLBACK'); return next(error); }
  finally { client?.release(); }
});

router.get('/admin/social/conversations/:id/assignment-history', requireAuth, requireAdmin, async (req, res, next) => {
  const id = uuid.safeParse(req.params.id);
  if (!id.success) return res.status(400).json({ success: false, message: 'معرف المحادثة غير صحيح.' });
  try {
    if (!(await conversationExists(id.data))) return res.status(404).json({ success: false, message: 'المحادثة غير موجودة.' });
    const result = await pool.query(
      `SELECT h.id,h.created_at AS "createdAt",a.full_name AS "assignedToName",b.full_name AS "assignedByName"
       FROM social_conversation_assignments h
       LEFT JOIN users a ON a.id=h.assigned_to_user_id
       LEFT JOIN users b ON b.id=h.assigned_by_user_id
       WHERE h.conversation_id=$1 ORDER BY h.created_at DESC LIMIT 100`, [id.data]
    );
    return res.json({ success: true, history: result.rows });
  } catch (error) { return next(error); }
});

router.get('/admin/social/conversations/:id/notes', requireAuth, requireAdmin, async (req, res, next) => {
  const id = uuid.safeParse(req.params.id);
  if (!id.success) return res.status(400).json({ success: false, message: 'معرف المحادثة غير صحيح.' });
  try {
    if (!(await conversationExists(id.data))) return res.status(404).json({ success: false, message: 'المحادثة غير موجودة.' });
    const result = await pool.query(
      `SELECT n.id,n.note_text AS text,n.created_at AS "createdAt",u.full_name AS "authorName"
       FROM social_internal_notes n LEFT JOIN users u ON u.id=n.author_user_id
       WHERE n.conversation_id=$1 ORDER BY n.created_at DESC LIMIT 100`, [id.data]
    );
    return res.json({ success: true, notes: result.rows });
  } catch (error) { return next(error); }
});

router.post('/admin/social/conversations/:id/notes', requireAuth, requireAdmin, async (req, res, next) => {
  const id = uuid.safeParse(req.params.id);
  const body = z.object({ text: z.string().trim().min(1).max(3000) }).safeParse(req.body);
  if (!id.success || !body.success) return res.status(400).json({ success: false, message: 'الملاحظة مطلوبة وبحد أقصى 3000 حرف.' });
  try {
    if (!(await conversationExists(id.data))) return res.status(404).json({ success: false, message: 'المحادثة غير موجودة.' });
    const result = await pool.query(
      `INSERT INTO social_internal_notes(conversation_id,author_user_id,note_text) VALUES($1,$2,$3)
       RETURNING id,note_text AS text,created_at AS "createdAt"`, [id.data, req.authUser!.id, body.data.text]
    );
    await pool.query("INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,details) VALUES($1,'social.internal_note_added','social_conversation',$2,'{}'::jsonb)", [req.authUser!.id, id.data]);
    return res.status(201).json({ success: true, note: result.rows[0] });
  } catch (error) { return next(error); }
});

router.get('/admin/social/canned-replies', requireAuth, requireAdmin, async (req, res, next) => {
  const channel = z.enum(['all','messenger','whatsapp','instagram']).default('all').safeParse(req.query.channel);
  if (!channel.success) return res.status(400).json({ success: false, message: 'القناة غير صحيحة.' });
  try {
    const result = await pool.query(
      `SELECT id,title,body,channel FROM social_canned_replies
       WHERE is_active=TRUE AND (channel='all' OR channel=$1) ORDER BY title`, [channel.data]
    );
    return res.json({ success: true, replies: result.rows });
  } catch (error) { return next(error); }
});

router.post('/admin/social/canned-replies', requireAuth, requireAdmin, async (req, res, next) => {
  const body = z.object({ title: z.string().trim().min(2).max(120), body: z.string().trim().min(1).max(3000), channel: z.enum(['all','messenger','whatsapp','instagram']).default('all') }).safeParse(req.body);
  if (!body.success) return res.status(400).json({ success: false, message: 'تحقق من عنوان ونص الرد والقناة.' });
  try {
    const result = await pool.query(
      `INSERT INTO social_canned_replies(title,body,channel,created_by_user_id) VALUES($1,$2,$3,$4)
       RETURNING id,title,body,channel`, [body.data.title, body.data.body, body.data.channel, req.authUser!.id]
    );
    await pool.query("INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,details) VALUES($1,'social.canned_reply_created','social_canned_reply',$2,$3)", [req.authUser!.id, result.rows[0].id, JSON.stringify({ channel: body.data.channel })]);
    return res.status(201).json({ success: true, reply: result.rows[0] });
  } catch (error) { return next(error); }
});

router.get('/admin/social/metrics/agents', requireAuth, requireAdmin, async (_req, res, next) => {
  try {
    const result = await pool.query(
      `SELECT u.id,u.full_name AS name,
        COUNT(c.id)::int AS assigned_conversations,
        COUNT(c.id) FILTER (WHERE c.status='open')::int AS open_conversations,
        COUNT(c.id) FILTER (WHERE c.status='closed')::int AS closed_conversations,
        COALESCE(SUM(c.unread_count),0)::int AS unread_messages
       FROM users u LEFT JOIN social_conversations c ON c.assigned_to_user_id=u.id
       WHERE u.is_active=TRUE AND u.user_type IN ('admin','staff')
       GROUP BY u.id,u.full_name ORDER BY assigned_conversations DESC,u.full_name`
    );
    return res.json({ success: true, agents: result.rows });
  } catch (error) { return next(error); }
});

router.get('/admin/social/metrics', requireAuth, requireAdmin, async (_req, res, next) => {
  try {
    const result = await pool.query(
      `SELECT COUNT(*)::int AS total,
        COUNT(*) FILTER (WHERE status='open')::int AS open,
        COUNT(*) FILTER (WHERE status='pending')::int AS pending,
        COUNT(*) FILTER (WHERE status='closed')::int AS closed,
        COUNT(*) FILTER (WHERE assigned_to_user_id IS NULL AND status<>'closed')::int AS unassigned,
        COALESCE(SUM(unread_count),0)::int AS unread
       FROM social_conversations`
    );
    return res.json({ success: true, metrics: result.rows[0] });
  } catch (error) { return next(error); }
});

export default router;
