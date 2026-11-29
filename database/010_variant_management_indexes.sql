-- LUNZERA V0.12: supporting indexes for variant management.
CREATE INDEX IF NOT EXISTS idx_variants_product_active_stock
  ON product_variants(product_id, is_active, stock_quantity);
CREATE INDEX IF NOT EXISTS idx_variants_attributes_gin
  ON product_variants USING GIN(attributes);
CREATE INDEX IF NOT EXISTS idx_stock_movements_variant_created
  ON stock_movements(variant_id, created_at DESC)
  WHERE variant_id IS NOT NULL;
