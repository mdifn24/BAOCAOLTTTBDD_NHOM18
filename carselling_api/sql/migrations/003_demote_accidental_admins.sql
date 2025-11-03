-- Migration: Demote accidental admin roles
-- This migration will set role_id to 'user' for any users who currently have the 'admin' role but should be normal users.
-- WARNING: Review before running in production.

START TRANSACTION;

-- Ensure 'user' role exists
INSERT IGNORE INTO roles (name) VALUES ('user');

-- Get user role id and admin role id (subqueries below will use them)
UPDATE users u
LEFT JOIN roles r_admin ON r_admin.name = 'admin'
LEFT JOIN roles r_user ON r_user.name = 'user'
SET u.role_id = r_user.id
WHERE u.role_id = r_admin.id;

-- Also remove entries in user_roles that assign admin except for a small allowlist (none by default)
-- NOTE: Some deployments may not have user_roles table. The optional cleanup of user_roles
-- will be attempted by the migration runner script instead of here to avoid errors.

COMMIT;
