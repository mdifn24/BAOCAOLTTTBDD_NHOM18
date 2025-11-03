-- Migration: Add latitude/longitude to showrooms and blocked flag to users
-- 004_add_showroom_lat_lng_and_user_block.sql

ALTER TABLE showrooms
  ADD COLUMN IF NOT EXISTS latitude DECIMAL(10,7) NULL,
  ADD COLUMN IF NOT EXISTS longitude DECIMAL(10,7) NULL;

ALTER TABLE users
  ADD COLUMN IF NOT EXISTS is_blocked TINYINT(1) DEFAULT 0;
