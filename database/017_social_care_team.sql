-- LUNZERA V0.88: social customer-care assignment, internal notes and saved replies.
ALTER TABLE social_conversations
  ADD COLUMN IF NOT EXISTS assigned_to_user_id UUID REFERENCES users(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_social_conversations_assignee
  ON social_conversations(assigned_to_user_id, status, last_message_at DESC);

CREATE TABLE IF NOT EXISTS social_conversation_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES social_conversations(id) ON DELETE CASCADE,
  assigned_to_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  assigned_by_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_social_assignment_history
  ON social_conversation_assignments(conversation_id, created_at DESC);

CREATE TABLE IF NOT EXISTS social_internal_notes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES social_conversations(id) ON DELETE CASCADE,
  author_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  note_text VARCHAR(3000) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_social_internal_notes
  ON social_internal_notes(conversation_id, created_at DESC);

CREATE TABLE IF NOT EXISTS social_canned_replies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title VARCHAR(120) NOT NULL,
  body VARCHAR(3000) NOT NULL,
  channel VARCHAR(20) NOT NULL DEFAULT 'all' CHECK (channel IN ('all','messenger','whatsapp','instagram')),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_by_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_social_canned_replies_active
  ON social_canned_replies(is_active, channel, title);
