-- V0.30: optional idempotency key for checkout retries (scoped per customer).
ALTER TABLE orders ADD COLUMN IF NOT EXISTS checkout_idempotency_key UUID;
CREATE UNIQUE INDEX IF NOT EXISTS orders_customer_checkout_key_unique
  ON orders(customer_id, checkout_idempotency_key)
  WHERE checkout_idempotency_key IS NOT NULL;
