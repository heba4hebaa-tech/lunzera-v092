-- V0.81: scoped design themes with isolated drafts and explicit publishing.
CREATE TABLE IF NOT EXISTS design_settings (
  scope VARCHAR(24) PRIMARY KEY CHECK (scope IN ('global','customer','admin','courier','web')),
  draft_config JSONB NOT NULL DEFAULT '{}'::jsonb,
  published_config JSONB NOT NULL DEFAULT '{}'::jsonb,
  updated_by UUID REFERENCES users(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  published_by UUID REFERENCES users(id) ON DELETE SET NULL,
  published_at TIMESTAMPTZ
);
INSERT INTO design_settings(scope,draft_config,published_config)
VALUES ('global', '{"template":"gold_luxe","colors":{"primary":"#D4AF37","secondary":"#8B45C5","background":"#0F0F14","text":"#F8F8F8"},"customTemplates":[]}'::jsonb,
        '{"template":"gold_luxe","colors":{"primary":"#D4AF37","secondary":"#8B45C5","background":"#0F0F14","text":"#F8F8F8"},"customTemplates":[]}'::jsonb)
ON CONFLICT(scope) DO NOTHING;
