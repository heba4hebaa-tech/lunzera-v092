# LUNZERA V0.92 — حالة النشر (Render + Neon)

-created: 2026-11-29

## الروابط

| المكوّن | الرابط | الحالة |
|---|---|---|
| واجهة API | https://lunzera-api.onrender.com | live، `/api/ready` → 200 `database: connected` |
| لوحة الإدارة | https://lunzera-admin.onrender.com | live (Rendering Static Site، صفر ساعات إطلاق) |
| المستودع | https://github.com/heba4hebaa-tech/lunzera-v092 | الكود مرفوع، autoDeploy مفعّل |

## قاعدة البيانات

- مشروع Neon موجود، استُخدمت قاعدة **جديدة** اسمها `lunzera_v092` حتى لا تتأثر بيانات `neondb` القديمة.
- طُبّقت كل ملفات `database/*.sql` العشرون عبر `services/api/scripts/migrate.mjs`.
- سجل `schema_migrations` يمنع إعادة تطبيق نفس الـ migration.

## التطبيقات (APK)

الملفات في `releases/` (غير متتبعة بواسطة Git):

- `lunzera-shop-v0.92.apk` — `com.lunzera.shop`
- `lunzera-admin-v0.92.apk` — `com.lunzera.admin`
- `lunzera-delivery-v0.92.apk` — `com.lunzera.delivery`

كلها مبنية بالأمر:

```powershell
flutter build apk --release --dart-define=LUNZERA_API_URL=https://lunzera-api.onrender.com/api
```

## ملاحظات تشغيلية

- الخطة المجانية ل Render تمنح 750 ساعة إطلاق شهرياً لكل مساحة عمل. لوحة الإدارة موقع ثابت فلا تستهلك ساعات.
- خدمة API المجانية تنام بعد ~15 دقيقة بلا حركة؛ أول طلب بعدها يستغرق ~50 ثانية للاستيقاظ.
- أي تعديل على متغيرات `NEXT_PUBLIC_*` يتطلب إعادة بناء الموقع الثابت.
- ملف الأسرار المحلي `C:\build\deploy-secrets.ps1` خارج المستودع ولا يُرفع إلى GitHub.
