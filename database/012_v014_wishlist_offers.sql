-- LUNZERA V0.14: favorites, timed offers and product sales analytics
CREATE TABLE IF NOT EXISTS customer_favorites (
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY(user_id, product_id)
);
CREATE INDEX IF NOT EXISTS idx_customer_favorites_product ON customer_favorites(product_id);
CREATE TABLE IF NOT EXISTS product_offers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  title_ar VARCHAR(180) NOT NULL,
  discount_type VARCHAR(12) NOT NULL CHECK(discount_type IN ('percent','fixed')),
  discount_value NUMERIC(14,3) NOT NULL CHECK(discount_value>0),
  starts_at TIMESTAMPTZ,
  ends_at TIMESTAMPTZ,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_by UUID REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK(discount_type<>'percent' OR discount_value<=100),
  CHECK(ends_at IS NULL OR starts_at IS NULL OR ends_at>starts_at)
);
CREATE INDEX IF NOT EXISTS idx_product_offers_live ON product_offers(is_active,starts_at,ends_at);
CREATE INDEX IF NOT EXISTS idx_product_offers_product ON product_offers(product_id);
