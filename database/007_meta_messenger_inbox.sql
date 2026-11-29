-- LUNZERA V0.7: Meta Messenger inbox foundation
CREATE TABLE IF NOT EXISTS social_conversations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider VARCHAR(30) NOT NULL DEFAULT 'messenger',
  page_id VARCHAR(100) NOT NULL,
  participant_psid VARCHAR(160) NOT NULL,
  participant_name VARCHAR(200),
  customer_id UUID REFERENCES users(id) ON DELETE SET NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'open' CHECK (status IN ('open','pending','closed')),
  last_message_text TEXT,
  last_message_at TIMESTAMPTZ,
  unread_count INTEGER NOT NULL DEFAULT 0 CHECK (unread_count >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(provider, page_id, participant_psid)
);

CREATE TABLE IF NOT EXISTS social_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES social_conversations(id) ON DELETE CASCADE,
  provider_message_id VARCHAR(220) UNIQUE,
  direction VARCHAR(10) NOT NULL CHECK (direction IN ('inbound','outbound')),
  message_text TEXT,
  attachments JSONB NOT NULL DEFAULT '[]'::jsonb,
  delivery_status VARCHAR(20) NOT NULL DEFAULT 'received',
  sent_by UUID REFERENCES users(id) ON DELETE SET NULL,
  provider_timestamp TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS social_webhook_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider VARCHAR(30) NOT NULL,
  event_key VARCHAR(240) NOT NULL UNIQUE,
  received_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_social_conversations_last_message
  ON social_conversations(last_message_at DESC NULLS LAST);
CREATE INDEX IF NOT EXISTS idx_social_conversations_status
  ON social_conversations(status, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_social_messages_conversation
  ON social_messages(conversation_id, created_at ASC);
