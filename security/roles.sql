-- roles.sql
-- Role management best practices: least privilege, separation of concerns
--
-- Usage: psql -d mydb -f security/roles.sql
-- Adjust database/schema names before running.

-- ── Role definitions ──────────────────────────────────────────────────────────

-- Read-only role (analysts, reporting tools)
DO $$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_readonly') THEN
    CREATE ROLE app_readonly NOLOGIN;
  END IF;
END $$;

GRANT CONNECT ON DATABASE myapp TO app_readonly;
GRANT USAGE ON SCHEMA public TO app_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO app_readonly;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT SELECT ON TABLES TO app_readonly;

-- Read-write role (application backend)
DO $$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_readwrite') THEN
    CREATE ROLE app_readwrite NOLOGIN;
  END IF;
END $$;

GRANT CONNECT ON DATABASE myapp TO app_readwrite;
GRANT USAGE ON SCHEMA public TO app_readwrite;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_readwrite;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_readwrite;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_readwrite;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO app_readwrite;

-- ── Application users ─────────────────────────────────────────────────────────

-- API service account
DO $$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'api_user') THEN
    CREATE ROLE api_user LOGIN PASSWORD 'CHANGE_ME' IN ROLE app_readwrite;
  END IF;
END $$;

-- Analytics / BI read-only user
DO $$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'analytics_user') THEN
    CREATE ROLE analytics_user LOGIN PASSWORD 'CHANGE_ME' IN ROLE app_readonly;
  END IF;
END $$;

-- ── Audit: show current role grants ───────────────────────────────────────────
\echo ''
\echo '=== ROLE MEMBERSHIP ==='
SELECT
    r.rolname           AS role,
    m.rolname           AS member,
    g.rolname           AS granted_by
FROM pg_auth_members am
JOIN pg_roles r ON r.oid = am.roleid
JOIN pg_roles m ON m.oid = am.member
JOIN pg_roles g ON g.oid = am.grantor
ORDER BY r.rolname, m.rolname;

\echo ''
\echo '=== SUPERUSERS (should be minimal) ==='
SELECT rolname FROM pg_roles WHERE rolsuper = true ORDER BY rolname;
