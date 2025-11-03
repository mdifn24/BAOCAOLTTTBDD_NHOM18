-- Migration: add buyer fields to orders table
ALTER TABLE orders
  ADD COLUMN buyer_name VARCHAR(255) DEFAULT NULL,
  ADD COLUMN buyer_phone VARCHAR(50) DEFAULT NULL,
  ADD COLUMN buyer_address TEXT DEFAULT NULL;
