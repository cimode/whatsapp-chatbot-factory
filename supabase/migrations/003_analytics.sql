-- WhatsApp Chatbot Factory: Analytics
-- Daily aggregation table for monitoring chatbot performance.

CREATE TABLE IF NOT EXISTS analytics_daily (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  date DATE NOT NULL,
  instance_name TEXT NOT NULL,
  total_messages_in INTEGER DEFAULT 0,
  total_messages_out INTEGER DEFAULT 0,
  unique_conversations INTEGER DEFAULT 0,
  total_tokens INTEGER DEFAULT 0,
  avg_response_time_ms NUMERIC,
  audio_messages INTEGER DEFAULT 0,
  image_messages INTEGER DEFAULT 0,
  file_messages INTEGER DEFAULT 0,
  UNIQUE(date, instance_name)
);

CREATE INDEX IF NOT EXISTS idx_analytics_date ON analytics_daily(date DESC);
CREATE INDEX IF NOT EXISTS idx_analytics_instance ON analytics_daily(instance_name);

-- View for quick daily summary
CREATE OR REPLACE VIEW analytics_summary AS
SELECT
  date,
  instance_name,
  total_messages_in,
  total_messages_out,
  unique_conversations,
  total_tokens,
  ROUND(avg_response_time_ms) AS avg_response_time_ms,
  audio_messages + image_messages + file_messages AS media_messages
FROM analytics_daily
ORDER BY date DESC, instance_name;
