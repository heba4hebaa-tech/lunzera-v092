import { Router } from 'express';
import { z } from 'zod';
import { pool } from './db';
import { requireAuth, requireAdmin } from './auth';

const router = Router();
router.use(requireAuth, requireAdmin);
const uuid = z.string().uuid();

router.get('/admin/marketing/calendar', async (req,res,next)=>{
 try {
  const q=z.object({from:z.string().datetime().optional(),to:z.string().datetime().optional(),channel:z.enum(['facebook','instagram']).optional()}).safeParse(req.query);
  if(!q.success)return res.status(400).json({success:false,message:'نطاق التقويم غير صحيح.'});
  const v:any[]=[]; const w:string[]=[];
  if(q.data.from){v.push(q.data.from);w.push(`COALESCE(scheduled_at,created_at)>=$${v.length}`)}
  if(q.data.to){v.push(q.data.to);w.push(`COALESCE(scheduled_at,created_at)<=$${v.length}`)}
  if(q.data.channel){v.push(q.data.channel);w.push(`channel=$${v.length}`)}
  const r=await pool.query(`SELECT id,title,body,channel,media_url AS "mediaUrl",scheduled_at AS "scheduledAt",status,campaign_id AS "campaignId",created_at AS "createdAt" FROM marketing_posts ${w.length?'WHERE '+w.join(' AND '):''} ORDER BY COALESCE(scheduled_at,created_at) LIMIT 500`,v);
  res.json({success:true,posts:r.rows});
 }catch(e){next(e)}
});
router.post('/admin/marketing/posts',async(req,res,next)=>{
 const p=z.object({title:z.string().trim().min(2).max(180),body:z.string().trim().min(1).max(10000),channel:z.enum(['facebook','instagram']),mediaUrl:z.string().url().max(2000).optional().nullable(),scheduledAt:z.string().datetime().optional().nullable(),campaignId:uuid.optional().nullable()}).safeParse(req.body);
 if(!p.success)return res.status(400).json({success:false,message:'تحقق من عنوان المنشور ومحتواه والقناة.'});
 try{const r=await pool.query(`INSERT INTO marketing_posts(title,body,channel,media_url,scheduled_at,campaign_id,created_by,status) VALUES($1,$2,$3,$4,$5,$6,$7,'draft') RETURNING id,title,body,channel,status,scheduled_at AS "scheduledAt"`,[p.data.title,p.data.body,p.data.channel,p.data.mediaUrl||null,p.data.scheduledAt||null,p.data.campaignId||null,req.authUser!.id]);
 await pool.query("INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,details) VALUES($1,'marketing.post_created','marketing_post',$2,$3)",[req.authUser!.id,r.rows[0].id,JSON.stringify({channel:p.data.channel})]);res.status(201).json({success:true,post:r.rows[0]});}catch(e){next(e)}
});
router.patch('/admin/marketing/posts/:id/submit',async(req,res,next)=>{
 const id=uuid.safeParse(req.params.id);if(!id.success)return res.status(400).json({success:false,message:'معرف المنشور غير صحيح.'});
 try{const r=await pool.query(`UPDATE marketing_posts SET status='pending_approval',updated_at=NOW() WHERE id=$1 AND status='draft' RETURNING id,status`,[id.data]);if(!r.rowCount)return res.status(409).json({success:false,message:'المنشور غير موجود أو ليس مسودة.'});res.json({success:true,post:r.rows[0]});}catch(e){next(e)}
});
router.patch('/admin/marketing/posts/:id/approve',async(req,res,next)=>{
 const id=uuid.safeParse(req.params.id);if(!id.success)return res.status(400).json({success:false,message:'معرف المنشور غير صحيح.'});
 try{const r=await pool.query(`UPDATE marketing_posts SET status=CASE WHEN scheduled_at IS NULL OR scheduled_at<=NOW() THEN 'approved' ELSE 'scheduled' END,approved_by=$2,approved_at=NOW(),updated_at=NOW() WHERE id=$1 AND status='pending_approval' RETURNING id,status,scheduled_at AS "scheduledAt"`,[id.data,req.authUser!.id]);if(!r.rowCount)return res.status(409).json({success:false,message:'المنشور غير موجود أو لم يرسل للموافقة.'});await pool.query("INSERT INTO audit_logs(actor_user_id,action,entity_type,entity_id,details) VALUES($1,'marketing.post_approved','marketing_post',$2,'{}'::jsonb)",[req.authUser!.id,id.data]);res.json({success:true,post:r.rows[0],note:'تم الاعتماد. النشر الخارجي يحتاج موصل Meta مفعلاً؛ لم يتم إرسال المنشور إلى المنصة.'});}catch(e){next(e)}
});
router.get('/admin/marketing/campaigns',async(_req,res,next)=>{try{const r=await pool.query(`SELECT c.id,c.name,c.objective,c.description,c.starts_at AS "startsAt",c.ends_at AS "endsAt",c.status,coupon.code AS "couponCode",c.created_at AS "createdAt" FROM marketing_campaigns c LEFT JOIN coupons coupon ON coupon.id=c.coupon_id ORDER BY c.created_at DESC LIMIT 200`);res.json({success:true,campaigns:r.rows})}catch(e){next(e)}});
router.post('/admin/marketing/campaigns',async(req,res,next)=>{
 const p=z.object({name:z.string().trim().min(2).max(160),objective:z.enum(['awareness','sales','traffic','retention']).default('awareness'),description:z.string().max(5000).optional(),startsAt:z.string().datetime().optional().nullable(),endsAt:z.string().datetime().optional().nullable()}).refine(x=>!x.startsAt||!x.endsAt||new Date(x.endsAt)>new Date(x.startsAt)).safeParse(req.body);
 if(!p.success)return res.status(400).json({success:false,message:'بيانات الحملة أو تواريخها غير صحيحة.'});
 try{const r=await pool.query(`INSERT INTO marketing_campaigns(name,objective,description,starts_at,ends_at,created_by) VALUES($1,$2,$3,$4,$5,$6) RETURNING id,name,objective,status,starts_at AS "startsAt",ends_at AS "endsAt"`,[p.data.name,p.data.objective,p.data.description||null,p.data.startsAt||null,p.data.endsAt||null,req.authUser!.id]);res.status(201).json({success:true,campaign:r.rows[0]})}catch(e){next(e)}
});
router.post('/admin/marketing/campaigns/:id/coupon',async(req,res,next)=>{
 const id=uuid.safeParse(req.params.id);const p=z.object({code:z.string().trim().min(3).max(48).regex(/^[A-Za-z0-9_-]+$/),discountType:z.enum(['percent','fixed']),discountValue:z.number().positive().finite().max(1000000),minSubtotalLyd:z.number().min(0).default(0),usageLimit:z.number().int().positive().optional(),startsAt:z.string().datetime().optional().nullable(),expiresAt:z.string().datetime().optional().nullable()}).refine(x=>x.discountType!=='percent'||x.discountValue<=100).refine(x=>!x.startsAt||!x.expiresAt||new Date(x.expiresAt)>new Date(x.startsAt)).safeParse(req.body);
 if(!id.success||!p.success)return res.status(400).json({success:false,message:'بيانات الكوبون غير صحيحة.'});
 const client=await pool.connect();try{await client.query('BEGIN');const c=await client.query('SELECT id FROM marketing_campaigns WHERE id=$1 FOR UPDATE',[id.data]);if(!c.rowCount){await client.query('ROLLBACK');return res.status(404).json({success:false,message:'الحملة غير موجودة.'})}const r=await client.query(`INSERT INTO coupons(code,description,discount_type,discount_value,min_subtotal_lyd,usage_limit,starts_at,expires_at,created_by) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING id,code,discount_type AS "discountType",discount_value AS "discountValue",starts_at AS "startsAt",expires_at AS "expiresAt"`,[p.data.code.toUpperCase(),`كوبون حملة ${id.data}`,p.data.discountType,p.data.discountValue,p.data.minSubtotalLyd,p.data.usageLimit||null,p.data.startsAt||null,p.data.expiresAt||null,req.authUser!.id]);await client.query('UPDATE marketing_campaigns SET coupon_id=$2,updated_at=NOW() WHERE id=$1',[id.data,r.rows[0].id]);await client.query('COMMIT');res.status(201).json({success:true,coupon:r.rows[0]})}catch(e){await client.query('ROLLBACK');next(e)}finally{client.release()}
});
export default router;
