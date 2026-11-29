-- LUNZERA V0.13: coupon management and checkout redemption
CREATE TABLE IF NOT EXISTS coupons (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code VARCHAR(48) NOT NULL UNIQUE,
  description VARCHAR(240),
  discount_type VARCHAR(16) NOT NULL CHECK (discount_type IN ('percent','fixed')),
  discount_value NUMERIC(14,3) NOT NULL CHECK (discount_value > 0),
  min_subtotal_lyd NUMERIC(14,3) NOT NULL DEFAULT 0 CHECK (min_subtotal_lyd >= 0),
  max_discount_lyd NUMERIC(14,3),
  usage_limit INTEGER CHECK (usage_limit IS NULL OR usage_limit > 0),
  per_user_limit INTEGER NOT NULL DEFAULT 1 CHECK (per_user_limit > 0),
  starts_at TIMESTAMPTZ,
  expires_at TIMESTAMPTZ,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_by UUID REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (discount_type <> 'percent' OR discount_value <= 100),
  CHECK (max_discount_lyd IS NULL OR max_discount_lyd >= 0),
  CHECK (expires_at IS NULL OR starts_at IS NULL OR expires_at > starts_at)
);
CREATE TABLE IF NOT EXISTS coupon_redemptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  coupon_id UUID NOT NULL REFERENCES coupons(id),
  user_id UUID NOT NULL REFERENCES users(id),
  order_id UUID NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE,
  discount_lyd NUMERIC(14,3) NOT NULL CHECK (discount_lyd >= 0),
  redeemed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
ALTER TABLE orders ADD COLUMN IF NOT EXISTS coupon_code VARCHAR(48);
CREATE INDEX IF NOT EXISTS idx_coupons_active_dates ON coupons(is_active, starts_at, expires_at);
CREATE INDEX IF NOT EXISTS idx_coupon_redemptions_coupon_user ON coupon_redemptions(coupon_id,user_id);
