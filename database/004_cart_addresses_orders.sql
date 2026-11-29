-- LUNZERA V0.4: persistent carts, address ownership and order snapshots
ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS address_snapshot JSONB,
  ADD COLUMN IF NOT EXISTS payment_status VARCHAR(24) NOT NULL DEFAULT 'unpaid',
  ADD COLUMN IF NOT EXISTS notes TEXT;

ALTER TABLE order_items
  ADD COLUMN IF NOT EXISTS variant_id UUID REFERENCES product_variants(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS line_total_lyd NUMERIC(14,3);

UPDATE order_items SET line_total_lyd = quantity * unit_price_lyd WHERE line_total_lyd IS NULL;
ALTER TABLE order_items ALTER COLUMN line_total_lyd SET NOT NULL;

CREATE TABLE IF NOT EXISTS cart_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  variant_id UUID REFERENCES product_variants(id) ON DELETE CASCADE,
  quantity NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_cart_user_product_variant
  ON cart_items(user_id, product_id, COALESCE(variant_id, '00000000-0000-0000-0000-000000000000'::uuid));
CREATE INDEX IF NOT EXISTS idx_cart_user ON cart_items(user_id);
CREATE INDEX IF NOT EXISTS idx_addresses_user ON addresses(user_id);
CREATE INDEX IF NOT EXISTS idx_orders_customer_status ON orders(customer_id, status, created_at DESC);

-- Delivery fee can be configured in store_settings; default remains zero until set by the owner.
INSERT INTO store_settings(setting_key, setting_value)
VALUES ('delivery_fee_lyd', '0'::jsonb)
ON CONFLICT (setting_key) DO NOTHING;
