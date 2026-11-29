-- LUNZERA V0.2 foundation: permissions, store settings, inventory and indexes
CREATE TABLE IF NOT EXISTS permissions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  permission_key VARCHAR(120) NOT NULL UNIQUE,
  description_ar VARCHAR(240) NOT NULL
);

CREATE TABLE IF NOT EXISTS role_permissions (
  role_id UUID NOT NULL REFERENCES roles(id) ON DELETE CASCADE,
  permission_id UUID NOT NULL REFERENCES permissions(id) ON DELETE CASCADE,
  PRIMARY KEY (role_id, permission_id)
);

CREATE TABLE IF NOT EXISTS store_settings (
  setting_key VARCHAR(120) PRIMARY KEY,
  setting_value JSONB NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS warehouses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name_ar VARCHAR(160) NOT NULL,
  address_text TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS inventory_balances (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  warehouse_id UUID NOT NULL REFERENCES warehouses(id) ON DELETE CASCADE,
  quantity NUMERIC(14,3) NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(product_id, warehouse_id)
);

CREATE TABLE IF NOT EXISTS product_variants (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  sku VARCHAR(80) UNIQUE,
  color_name VARCHAR(80),
  size_name VARCHAR(80),
  price_lyd NUMERIC(14,3) CHECK (price_lyd >= 0),
  is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE INDEX IF NOT EXISTS idx_inventory_product_warehouse ON inventory_balances(product_id, warehouse_id);
CREATE INDEX IF NOT EXISTS idx_product_variants_product ON product_variants(product_id);

INSERT INTO store_settings(setting_key, setting_value) VALUES
 ('store_name', '"LUNZERA"'::jsonb),
 ('currency', '"LYD"'::jsonb),
 ('default_language', '"ar"'::jsonb),
 ('supported_languages', '["ar","en"]'::jsonb),
 ('brand_primary', '"#C21868"'::jsonb),
 ('brand_secondary', '"#FCE7F3"'::jsonb)
ON CONFLICT (setting_key) DO NOTHING;

INSERT INTO permissions(permission_key, description_ar) VALUES
 ('dashboard.view','عرض لوحة المؤشرات'),
 ('products.manage','إدارة المنتجات'),
 ('orders.manage','إدارة الطلبات'),
 ('inventory.manage','إدارة المخزون'),
 ('customers.manage','إدارة العملاء'),
 ('couriers.manage','إدارة المندوبين'),
 ('reports.view','عرض التقارير'),
 ('settings.manage','إدارة إعدادات المتجر'),
 ('staff.manage','إدارة الموظفين والصلاحيات')
ON CONFLICT (permission_key) DO NOTHING;
