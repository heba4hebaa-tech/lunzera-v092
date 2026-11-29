-- LUNZERA V0.86: Instagram Direct conversations share the social inbox tables.
-- Provider/account isolation is enforced by the provider + page_id unique key.
CREATE INDEX IF NOT EXISTS idx_social_instagram_conversations
  ON social_conversations(provider, page_id, last_message_at DESC)
  WHERE provider = 'instagram';

CREATE INDEX IF NOT EXISTS idx_social_instagram_participant
  ON social_conversations(participant_psid)
  WHERE provider = 'instagram';
