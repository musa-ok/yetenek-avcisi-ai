-- Highlight v1 columns for players_multivideo (run once on prod Postgres/SQLite)
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS analysis_type VARCHAR(32) DEFAULT 'slot_v1';
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS highlight_video_url VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS recommended_position VARCHAR;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS recommended_position_confidence INTEGER;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS position_rationale TEXT;
ALTER TABLE players_multivideo ADD COLUMN IF NOT EXISTS position_source VARCHAR(32);

UPDATE players_multivideo SET analysis_type = 'slot_v1' WHERE analysis_type IS NULL;
