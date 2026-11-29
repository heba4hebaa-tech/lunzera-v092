-- LUNZERA V0.5: administration, audit and inventory movements
ALTER TABLE orders ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE orders ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMPTZ;
ALTER TABLE orders ADD COLUMN IF NOT EXISTS admin_notes TEXT;

CREATE TABLE IF NOT EXISTS stock_movements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id),
  variant_id UUID REFERENCES product_variants(id) ON DELETE SET NULL,
  movement_type VARCHAR(24) NOT NULL CHECK (movement_type IN ('in','out','adjustment','sale','return')),
  quantity NUMERIC(14,3) NOT NULL,
  before_quantity NUMERIC(14,3) NOT NULL,
  after_quantity NUMERIC(14,3) NOT NULL,
  reason VARCHAR(240),
  reference_type VARCHAR(40),
  reference_id UUID,
  actor_user_id UUID REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_orders_created ON orders(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_orders_customer ON orders(customer_id);
CREATE INDEX IF NOT EXISTS idx_stock_movements_created ON stock_movements(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_stock_movements_variant ON stock_movements(variant_id, created_at DESC);

INSERT INTO permissions(permission_key, description_ar) VALUES
 ('orders.update_status','تحديث حالات الطلبات'),
 ('orders.view_all','عرض جميع الطلبات'),
 ('inventory.adjust','تعديل المخزون'),
 ('customers.view','عرض العملاء'),
 ('staff.view','عرض الموظفين')
ON CONFLICT (permission_key) DO NOTHING;
