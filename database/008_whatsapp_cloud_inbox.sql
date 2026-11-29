-- LUNZERA V0.8: WhatsApp Cloud API inbox indexes.
-- Conversations/messages are shared with Messenger through the provider column.
CREATE INDEX IF NOT EXISTS idx_social_whatsapp_conversations
  ON social_conversations(provider, page_id, last_message_at DESC)
  WHERE provider = 'whatsapp';

CREATE INDEX IF NOT EXISTS idx_social_whatsapp_participant
  ON social_conversations(participant_psid)
  WHERE provider = 'whatsapp';
