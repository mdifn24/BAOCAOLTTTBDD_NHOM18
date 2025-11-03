-- Migration: Add rejection reason to cars for approval workflow
-- 006_add_rejection_reason_to_cars.sql

ALTER TABLE cars
  ADD COLUMN IF NOT EXISTS rejection_reason TEXT NULL;
