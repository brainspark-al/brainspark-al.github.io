-- 0006b · Zbatuar në Supabase më 2026-11-07 (version 20261107223821). Skedari shtohet më 2026-12-05
-- vetëm që repo të përputhet 1:1 me `list_migrations`. Përmbajtja është e njëjtë me atë në server.
-- (E njëjta gjë është edhe në fund të 0006_phase2_submissions.sql.)
alter function app.epoch(timestamptz) set search_path = pg_catalog;
alter function app.parse_number(text) set search_path = pg_catalog;
