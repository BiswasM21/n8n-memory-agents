-- n8n Memory Agent - PostgreSQL Schema
-- This script initializes the database for the memory agent

-- Create user if not exists (from docker-compose env)
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'n8n_user') THEN
        CREATE USER n8n_user WITH PASSWORD 'your_secure_password';
    END IF;
END
$$;

-- Grant privileges
GRANT ALL PRIVILEGES ON SCHEMA public TO n8n_user;

-- ===========================================
-- Chat History Table
-- Stores all conversation messages
-- ===========================================
CREATE TABLE IF NOT EXISTS chat_history (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL CHECK (role IN ('user', 'assistant', 'system')),
    content TEXT NOT NULL,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Indexes for chat_history
CREATE INDEX IF NOT EXISTS idx_chat_user_id ON chat_history(user_id);
CREATE INDEX IF NOT EXISTS idx_chat_created_at ON chat_history(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_chat_user_created ON chat_history(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_chat_role ON chat_history(role);

-- ===========================================
-- User Context Table
-- Stores user preferences and metadata
-- ===========================================
CREATE TABLE IF NOT EXISTS user_context (
    user_id VARCHAR(255) PRIMARY KEY,
    user_name VARCHAR(255),
    preferences JSONB DEFAULT '{}',
    metadata JSONB DEFAULT '{}',
    first_seen_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    last_interaction_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    message_count INTEGER DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Index for user context
CREATE INDEX IF NOT EXISTS idx_user_last_seen ON user_context(last_interaction_at DESC);

-- ===========================================
-- Session Table
-- Tracks active conversation sessions
-- ===========================================
CREATE TABLE IF NOT EXISTS sessions (
    session_id VARCHAR(255) PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL REFERENCES user_context(user_id) ON DELETE CASCADE,
    started_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    ended_at TIMESTAMP WITH TIME ZONE,
    message_count INTEGER DEFAULT 0,
    metadata JSONB DEFAULT '{}'
);

-- Indexes for sessions
CREATE INDEX IF NOT EXISTS idx_session_user ON sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_session_active ON sessions(user_id, ended_at) WHERE ended_at IS NULL;

-- ===========================================
-- Functions
-- ===========================================

-- Function to update user context
CREATE OR REPLACE FUNCTION update_user_context()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO user_context (user_id, message_count, last_interaction_at, updated_at)
    VALUES (NEW.user_id, 1, NOW(), NOW())
    ON CONFLICT (user_id) DO UPDATE SET
        message_count = user_context.message_count + 1,
        last_interaction_at = NOW(),
        updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Trigger to auto-update user context
DROP TRIGGER IF EXISTS trigger_update_user_context ON chat_history;
CREATE TRIGGER trigger_update_user_context
    AFTER INSERT ON chat_history
    FOR EACH ROW
    EXECUTE FUNCTION update_user_context();

-- Function to get recent conversation
CREATE OR REPLACE FUNCTION get_recent_conversation(
    p_user_id VARCHAR,
    p_limit INTEGER DEFAULT 20
)
RETURNS TABLE (
    id INTEGER,
    role VARCHAR,
    content TEXT,
    created_at TIMESTAMP WITH TIME ZONE
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        ch.id,
        ch.role,
        ch.content,
        ch.created_at
    FROM chat_history ch
    WHERE ch.user_id = p_user_id
    ORDER BY ch.created_at DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- Function to clear old messages (for maintenance)
CREATE OR REPLACE FUNCTION clear_old_messages(
    p_days_to_keep INTEGER DEFAULT 90
)
RETURNS INTEGER AS $$
DECLARE
    v_deleted INTEGER;
BEGIN
    DELETE FROM chat_history
    WHERE created_at < NOW() - (p_days_to_keep || ' days')::INTERVAL;

    GET DIAGNOSTICS v_deleted = ROW_COUNT;
    RETURN v_deleted;
END;
$$ LANGUAGE plpgsql;

-- ===========================================
-- Views
-- ===========================================

-- View for recent user activity
CREATE OR REPLACE VIEW user_activity AS
SELECT
    u.user_id,
    u.user_name,
    u.message_count,
    u.last_interaction_at,
    u.first_seen_at,
    (
        SELECT COUNT(DISTINCT DATE(ch.created_at))
        FROM chat_history ch
        WHERE ch.user_id = u.user_id
    ) as active_days,
    (
        SELECT ch.content
        FROM chat_history ch
        WHERE ch.user_id = u.user_id
        ORDER BY ch.created_at DESC
        LIMIT 1
    ) as last_message
FROM user_context u;

-- Grant permissions
GRANT ALL ON ALL TABLES IN SCHEMA public TO n8n_user;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO n8n_user;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO n8n_user;

-- ===========================================
-- Comments
-- ===========================================
COMMENT ON TABLE chat_history IS 'Stores all conversation messages for the memory agent';
COMMENT ON TABLE user_context IS 'Stores user preferences and metadata';
COMMENT ON TABLE sessions IS 'Tracks conversation sessions';
COMMENT ON FUNCTION get_recent_conversation IS 'Retrieves recent conversation for a user';
COMMENT ON FUNCTION clear_old_messages IS 'Removes messages older than specified days';

SELECT 'Database schema created successfully!' as status;
