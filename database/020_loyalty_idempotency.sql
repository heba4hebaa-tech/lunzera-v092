-- LUNZERA V0.91: make CRM loyalty adjustments safely retryable.
-- Existing ledger rows remain valid; new API adjustments require a client idempotency key.
ALTER TABLE customer_loyalty_transactions
  ADD COLUMN IF NOT EXISTS idempotency_key VARCHAR(128),
  ADD COLUMN IF NOT EXISTS request_fingerprint CHAR(64);

CREATE UNIQUE INDEX IF NOT EXISTS uq_customer_loyalty_idempotency
  ON customer_loyalty_transactions(customer_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_customer_loyalty_actor_created
  ON customer_loyalty_transactions(actor_user_id, created_at DESC);
