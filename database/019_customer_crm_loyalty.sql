-- LUNZERA V0.90: CRM profiles, customer tags, internal notes, follow-up tasks and loyalty ledger.
CREATE TABLE IF NOT EXISTS customer_tags (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 name VARCHAR(60) NOT NULL UNIQUE,
 color VARCHAR(7) NOT NULL DEFAULT '#D5AD63' CHECK(color ~ '^#[0-9A-Fa-f]{6}$'),
 created_by UUID REFERENCES users(id) ON DELETE SET NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS customer_tag_assignments (
 customer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 tag_id UUID NOT NULL REFERENCES customer_tags(id) ON DELETE CASCADE,
 assigned_by UUID REFERENCES users(id) ON DELETE SET NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 PRIMARY KEY(customer_id,tag_id)
);
CREATE INDEX IF NOT EXISTS idx_customer_tag_assignments_tag ON customer_tag_assignments(tag_id,customer_id);
CREATE TABLE IF NOT EXISTS customer_notes (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 customer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 author_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
 note_text VARCHAR(3000) NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_customer_notes_customer ON customer_notes(customer_id,created_at DESC);
CREATE TABLE IF NOT EXISTS customer_tasks (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 customer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 title VARCHAR(180) NOT NULL,
 description VARCHAR(2000),
 due_at TIMESTAMPTZ,
 status VARCHAR(16) NOT NULL DEFAULT 'open' CHECK(status IN ('open','done','cancelled')),
 created_by UUID REFERENCES users(id) ON DELETE SET NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 completed_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_customer_tasks_due ON customer_tasks(status,due_at);
CREATE TABLE IF NOT EXISTS customer_loyalty_accounts (
 customer_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 balance_points INTEGER NOT NULL DEFAULT 0 CHECK(balance_points>=0),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS customer_loyalty_transactions (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 customer_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 actor_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
 points INTEGER NOT NULL CHECK(points<>0),
 reason VARCHAR(240) NOT NULL,
 balance_after INTEGER NOT NULL CHECK(balance_after>=0),
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_customer_loyalty_history ON customer_loyalty_transactions(customer_id,created_at DESC);
