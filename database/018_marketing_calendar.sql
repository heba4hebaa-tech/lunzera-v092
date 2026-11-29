-- LUNZERA V0.89: marketing calendar, campaigns and publishing approvals
CREATE TABLE IF NOT EXISTS marketing_campaigns (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 name VARCHAR(160) NOT NULL, objective VARCHAR(40) NOT NULL DEFAULT 'awareness',
 description TEXT, starts_at TIMESTAMPTZ, ends_at TIMESTAMPTZ,
 status VARCHAR(20) NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','active','paused','completed','archived')),
 coupon_id UUID REFERENCES coupons(id) ON DELETE SET NULL,
 created_by UUID REFERENCES users(id), created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 CHECK(ends_at IS NULL OR starts_at IS NULL OR ends_at>starts_at)
);
CREATE TABLE IF NOT EXISTS marketing_posts (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 campaign_id UUID REFERENCES marketing_campaigns(id) ON DELETE SET NULL,
 title VARCHAR(180) NOT NULL, body TEXT NOT NULL, channel VARCHAR(20) NOT NULL CHECK(channel IN ('facebook','instagram')),
 media_url TEXT, scheduled_at TIMESTAMPTZ, status VARCHAR(20) NOT NULL DEFAULT 'draft' CHECK(status IN ('draft','pending_approval','approved','scheduled','published','failed','cancelled')),
 approved_by UUID REFERENCES users(id), approved_at TIMESTAMPTZ, published_at TIMESTAMPTZ, external_post_id VARCHAR(180), last_error TEXT,
 created_by UUID REFERENCES users(id), created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_marketing_posts_calendar ON marketing_posts(scheduled_at,status,channel);
CREATE INDEX IF NOT EXISTS idx_marketing_campaigns_status ON marketing_campaigns(status,starts_at);
