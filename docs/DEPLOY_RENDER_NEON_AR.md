# LUNZERA — النشر المجاني على Render + Neon

هذا الدليل ينشر LUNZERA كاملاً باستخدام الخطط المجانية فقط:

| المكوّن | المنصة | الخطة | التكلفة |
|---|---|---|---|
| قاعدة البيانات | **Neon** (PostgreSQL) | Free — 0.5 GB | 0 |
| واجهة برمجية API | **Render** Web Service | Free — 750 ساعة/شهر | 0 |
| لوحة الإدارة | **Render** Static Site | Free — بدون ساعات إطلاق | 0 |
| تطبيقات الهاتف | بناء محلي APK | — | 0 |

> **لماذا لوحة الإدارة موقع ثابت؟** Render يمنح كل مساحة العمل **750 ساعة
> إطلاق مجانية شهرياً مشتركة بين كل الخدمات المجانية**. الموقع الثابت لا يستهلك
> أي ساعة، فتبقى الـ 750 ساعة كاملة لخدمة الـ API وحدها.

---

## 1) إنشاء قاعدة Neon (مجانية)

1. سجّل الدخول إلى <https://console.neon.tech> وأنشئ مشروعاً جديداً.
2. اختر خطة **Free** ومنطقة قريبة من Frankfurt (إن توفّرت) أو أقرب منطقة متاحة.
3. بعد إنشاء المشروع افتح **Connection Details** وانسخ الـ **pooled** connection string
   (يبدو هكذا):
   ```
   postgresql://neondb_owner:xxxx@ep-xxx.aws.neon.tech/lunzera?sslmode=require
   ```

## 2) تطبيق ملفات الترحيل على Neon

شغّل هذا الأمر مرة واحدة من جذر المشروع (يتطلب Node 18+):

```powershell
cd C:\build\LUNZERA\services\api
npm install
$env:DATABASE_URL = "الصق_رابط_الاتصال_هنا"
node scripts/migrate.mjs
```

السكربت يطبّق `database/*.sql` بالترتيب ويسجّل ما طُبّق في جدول
`schema_migrations`، فيمكن تشغيله مرة أخرى بأمان.

## 3) رفع الكود إلى GitHub

```powershell
cd C:\build\LUNZERA
git remote add origin https://github.com/USER/LUNZERA.git
git push -u origin master
```

## 4) النشر على Render

ملف `render.yaml` جاهز ويحتوي على تعريف الخدمتين (Blueprint).

### أ) خدمة الـ API
1. من لوحة Render: **New → Web Service** واربط المستودع.
2. اختر **Free** compute plan.
3. استخدم قيم `render.yaml` (يُقرأ تلقائياً عبر Blueprint):
   - Root Directory: `services/api`
   - Build Command: `npm install && npm run build`
   - Start Command: `node dist/server.js`
   - Health Check Path: `/api/ready`
4. أضف متغيرات البيئة:

   | المتغير | القيمة |
   |---|---|
   | `DATABASE_URL` | رابط Neon المنسوخ |
   | `CORS_ORIGIN` | `https://<اسم-الخدمة>.onrender.com` (عنوان لوحة الإدارة) |
   | `JWT_SECRET` | يُولَّد تلقائياً (64 حرفاً) |
   | `NODE_ENV` | `production` |
   | `PG_SSL_REJECT_UNAUTHORIZED` | `false` |

### ب) موقع لوحة الإدارة
1. **New → Static Site** واربط نفس المستودع.
2. القيم:
   - Build Command: `npm install && npm run build`
   - Publish Directory: `out`
3. متغيرات البيئة — **ثلاثة أسماء مختلف تستخدمها صفحات اللوحة اليوم**، ويجب
   أن تشير كلها إلى عنوان الـ API مع `/api`:

   | المتغير | القيمة |
   |---|---|
   | `NEXT_PUBLIC_LUNZERA_API_URL` | `https://<اسم-الخدمة>.onrender.com/api` |
   | `NEXT_PUBLIC_API_URL` | `نفس القيمة` |
   | `NEXT_PUBLIC_API_BASE_URL` | `نفس القيمة` |

   > هذه القيم تُدمج داخل ملفات JavaScript **أثناء البناء**، لذا أي تعديل عليها
   > يتطلب إعادة نشر الموقع.

5. بعد نشر الموقع، ضع عنوانه في `CORS_ORIGIN` الخاصة بالـ API وأعد نشر الـ API.

## 5) بناء ملفات التثبيت (APK)

المتطلبات: Flutter SDK + Android SDK + JDK (موجودة في هذا الجهاز).

```powershell
cd C:\build\LUNZERA\apps\shop_mobile
flutter build apk --release --dart-define=LUNZERA_API_URL=https://<اسم-الخدمة>.onrender.com/api
```

الملف الناتج:
`build\app\outputs\flutter-apk\app-release.apk`

كرّر نفسه في `admin_mobile` و`delivery_mobile`.

- **shop_mobile** → `com.lunzera.shop` (تطبيق العملاء)
- **admin_mobile** → `com.lunzera.admin` (تطبيق الإدارة)
- **delivery_mobile** → `com.lunzera.delivery` (تطبيق المندوب)

> ملف التثبيت غير موقّع بمفتاح إنتاج، لذا ستحتاج تفعيل «مصادر غير معروفة»
> عند التثبيت. للنشر على Google Play يجب توقيع الـ APK بمفتاحك الخاص.

---

## ملاحظات مهمة عن الخطة المجانية

- **الإيقاف المؤقت**: خدمة الـ API المجانية تتوقف بعد 15 دقيقة بلا حركة، وتعيد
  تشغيلها عند أول طلب خلال نحو دقيقة. هذا لا يخصم ساعات إطلاق.
- **ساعات الإطلاق**: 750 ساعة شهرياً لكل مساحة العمل. إذا استُهلكت، تُوقف
  الخدمات المجانية حتى بداية الشهر التالي.
- **الملفات المحلية تُفقد**: الأنظمة المجانية بلا قرص دائم، لذا كل البيانات
  يجب أن تبقى في Neon.
- **Neon لا ينتهي بعد 30 يوماً** (خلافاً لـ Render Postgres المجاني).
