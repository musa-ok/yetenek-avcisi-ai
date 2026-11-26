-- Yerel PostgreSQL şemasını kodla hizala (eksik kolonlar)
-- Güvenli: IF NOT EXISTS ile tekrar çalıştırılabilir

ALTER TABLE users ADD COLUMN IF NOT EXISTS fcm_device_token VARCHAR;
ALTER TABLE users ADD COLUMN IF NOT EXISTS last_login_fingerprint VARCHAR(64);
ALTER TABLE users ADD COLUMN IF NOT EXISTS city VARCHAR;
ALTER TABLE users ADD COLUMN IF NOT EXISTS referral_code VARCHAR(16);
ALTER TABLE users ADD COLUMN IF NOT EXISTS referred_by_user_id INTEGER REFERENCES users(id);

CREATE UNIQUE INDEX IF NOT EXISTS ix_users_referral_code ON users(referral_code) WHERE referral_code IS NOT NULL;

ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS previous_overall_rating INTEGER;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS profile_image_url VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS city VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS club_name VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS club_history TEXT;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS preferred_foot VARCHAR(20);
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS height_cm INTEGER;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS weight_kg INTEGER;

ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS analysis_status VARCHAR(20);
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS analysis_error TEXT;
CREATE INDEX IF NOT EXISTS ix_players_multivideo_analysis_status ON players_multivideo(analysis_status);

ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS kosu_slot INTEGER;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS kosu_skill_name VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS kosu_video_flat_url VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS kosu_video_uphill_url VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS kosu_videos_by_slot JSON;

ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS analysis_type VARCHAR(32) DEFAULT 'slot_v1';
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS highlight_video_url VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS recommended_position VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS recommended_position_confidence INTEGER;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS position_rationale TEXT;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS position_source VARCHAR(32);

UPDATE players_multivideo SET analysis_type = 'slot_v1' WHERE analysis_type IS NULL;

CREATE INDEX IF NOT EXISTS ix_players_multivideo_city ON players_multivideo(city);
CREATE INDEX IF NOT EXISTS ix_players_multivideo_analysis_type ON players_multivideo(analysis_type);
