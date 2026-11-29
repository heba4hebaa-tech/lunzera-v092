-- LUNZERA V0.6: courier assignment and privacy-conscious live location tracking
ALTER TABLE courier_assignments ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
CREATE UNIQUE INDEX IF NOT EXISTS uq_courier_active_order_assignment
  ON courier_assignments(order_id) WHERE status IN ('assigned','accepted','picked_up','out_for_delivery');
CREATE INDEX IF NOT EXISTS idx_courier_assignments_courier_status
  ON courier_assignments(courier_id,status,assigned_at DESC);

CREATE TABLE IF NOT EXISTS courier_location_updates (
  courier_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  latitude NUMERIC(10,7) NOT NULL CHECK(latitude BETWEEN -90 AND 90),
  longitude NUMERIC(10,7) NOT NULL CHECK(longitude BETWEEN -180 AND 180),
  heading NUMERIC(7,2),
  speed_mps NUMERIC(8,2),
  accuracy_m NUMERIC(8,2),
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_courier_location_recorded ON courier_location_updates(recorded_at DESC);

CREATE TABLE IF NOT EXISTS delivery_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  courier_id UUID NOT NULL REFERENCES users(id),
  event_type VARCHAR(32) NOT NULL CHECK(event_type IN ('assigned','accepted','picked_up','out_for_delivery','delivered','failed_delivery','location_shared')),
  note VARCHAR(500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_delivery_events_order ON delivery_events(order_id,created_at DESC);

INSERT INTO permissions(permission_key,description_ar) VALUES
 ('delivery.assign','تعيين المندوبين للطلبات'),
 ('delivery.track','متابعة مواقع المندوبين أثناء التوصيل')
ON CONFLICT(permission_key) DO NOTHING;
