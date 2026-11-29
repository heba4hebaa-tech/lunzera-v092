import { Router } from 'express';
import { randomUUID } from 'node:crypto';
import { S3Client, PutObjectCommand, ListObjectsV2Command, DeleteObjectCommand } from '@aws-sdk/client-s3';
import { getSignedUrl } from '@aws-sdk/s3-request-presigner';
import { z } from 'zod';
import { requireAuth, requireAdmin } from './auth';
import { pool } from './db';

const router = Router();

const endpoint = process.env.S3_ENDPOINT || undefined;
const bucket = process.env.S3_BUCKET || '';
const region = process.env.S3_REGION || 'auto';
const accessKeyId = process.env.S3_ACCESS_KEY_ID || '';
const secretAccessKey = process.env.S3_SECRET_ACCESS_KEY || '';
const publicBaseUrl = (process.env.S3_PUBLIC_BASE_URL || '').replace(/\/+$/, '');
const forcePathStyle = process.env.S3_FORCE_PATH_STYLE === 'true';

const s3Configured = Boolean(bucket && accessKeyId && secretAccessKey && publicBaseUrl);
const s3 = s3Configured ? new S3Client({
  region,
  endpoint,
  forcePathStyle,
  credentials: { accessKeyId, secretAccessKey }
}) : null;

const allowedTypes = new Set(['image/jpeg', 'image/png', 'image/webp', 'image/avif']);
const requestSchema = z.object({
  fileName: z.string().trim().min(1).max(180),
  contentType: z.string().trim().min(1).max(100),
  size: z.number().int().positive().max(8 * 1024 * 1024)
});

router.get('/admin/media/status', requireAuth, requireAdmin, (_req, res) => {
  return res.json({
    success: true,
    configured: s3Configured,
    maxFileSizeBytes: 8 * 1024 * 1024,
    allowedTypes: [...allowedTypes]
  });
});

router.get('/admin/media', requireAuth, requireAdmin, async (req, res, next) => {
  try {
    if (!s3 || !s3Configured) {
      return res.status(503).json({ success: false, message: 'لم يتم إعداد التخزين السحابي.' });
    }
    const limitValue = Number(req.query.limit ?? 50);
    if (!Number.isInteger(limitValue) || limitValue < 1 || limitValue > 100) {
      return res.status(400).json({ success: false, message: 'عدد العناصر المطلوب غير صحيح.' });
    }
    const continuationToken = typeof req.query.cursor === 'string' ? req.query.cursor : undefined;
    const result = await s3.send(new ListObjectsV2Command({
      Bucket: bucket,
      Prefix: 'lunzera/products/',
      MaxKeys: limitValue,
      ContinuationToken: continuationToken
    }));
    return res.json({
      success: true,
      items: (result.Contents || []).filter((item) => item.Key && item.Size !== undefined).map((item) => ({
        key: item.Key!,
        sizeBytes: item.Size!,
        lastModified: item.LastModified?.toISOString() || null,
        publicUrl: `${publicBaseUrl}/${item.Key}`
      })),
      nextCursor: result.IsTruncated ? result.NextContinuationToken || null : null
    });
  } catch (error) { return next(error); }
});

const deleteSchema = z.object({
  key: z.string().min(1).max(500).regex(/^lunzera\/products\/\d{4}-\d{2}-\d{2}\/[0-9a-f-]{36}\.(jpg|png|webp|avif)$/i)
});

router.delete('/admin/media', requireAuth, requireAdmin, async (req, res, next) => {
  try {
    if (!s3 || !s3Configured) {
      return res.status(503).json({ success: false, message: 'لم يتم إعداد التخزين السحابي.' });
    }
    const parsed = deleteSchema.safeParse(req.body);
    if (!parsed.success) return res.status(400).json({ success: false, message: 'مفتاح الصورة غير صالح.' });
    const publicUrl = `${publicBaseUrl}/${parsed.data.key}`;
    const used = await pool.query(
      'SELECT 1 FROM product_media WHERE media_url=$1 LIMIT 1', [publicUrl]
    );
    if (used.rowCount) {
      return res.status(409).json({ success: false, message: 'لا يمكن حذف الصورة لأنها مستخدمة في منتج. أزل ارتباطها بالمنتج أولاً.' });
    }
    await s3.send(new DeleteObjectCommand({ Bucket: bucket, Key: parsed.data.key }));
    return res.json({ success: true, message: 'تم حذف الصورة من مكتبة الوسائط.' });
  } catch (error) { return next(error); }
});

router.post('/admin/media/presign', requireAuth, requireAdmin, async (req, res, next) => {
  try {
    if (!s3 || !s3Configured) {
      return res.status(503).json({
        success: false,
        message: 'لم يتم إعداد التخزين السحابي. اضبط إعدادات S3 أو Cloudflare R2 في الخادم.'
      });
    }

    const parsed = requestSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({
        success: false,
        message: 'بيانات الصورة غير صحيحة. الحد الأقصى 8 ميغابايت والصيغ JPEG وPNG وWebP وAVIF.'
      });
    }

    const { contentType, size } = parsed.data;
    if (!allowedTypes.has(contentType.toLowerCase())) {
      return res.status(415).json({ success: false, message: 'صيغة الصورة غير مدعومة.' });
    }

    const extensionByType: Record<string, string> = {
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
      'image/avif': 'avif'
    };
    const key = `lunzera/products/${new Date().toISOString().slice(0, 10)}/${randomUUID()}.${extensionByType[contentType.toLowerCase()]}`;
    const command = new PutObjectCommand({
      Bucket: bucket,
      Key: key,
      ContentType: contentType,
      ContentLength: size,
      CacheControl: 'public, max-age=31536000, immutable'
    });
    const uploadUrl = await getSignedUrl(s3, command, { expiresIn: 300 });
    const publicUrl = `${publicBaseUrl}/${key}`;

    return res.json({
      success: true,
      uploadUrl,
      publicUrl,
      key,
      method: 'PUT',
      expiresInSeconds: 300,
      requiredHeaders: { 'Content-Type': contentType }
    });
  } catch (error) {
    return next(error);
  }
});

export default router;
