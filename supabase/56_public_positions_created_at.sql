-- Migration 56: expose positions.created_at on public_positions.
-- Run in the Supabase SQL editor, BEFORE deploying the second-row
-- translation keying (branch second-row-translations).
--
-- WHY THIS EXISTS
-- A candidate can hold more than one position on the same issue (second
-- rows: a later statement on an already-filled cell, conflicting or not).
-- The translations table keys by '<candidate>:<issue>' — one row per key —
-- so a second row currently shares the first row's translation on
-- non-English pages. The fix keys the OLDEST row in a cell bare
-- '<candidate>:<issue>' (every translation row built to date keeps
-- working, no data migration) and later rows '<candidate>:<issue>#2',
-- '#3', ... — and "oldest" needs the row's import time. positions has
-- created_at (default now()), but public_positions has an explicit
-- column list that does not include it. A view never picks up columns
-- added to its table later, so this recreates the view with created_at
-- added AT THE END of the column list: CREATE OR REPLACE VIEW matches
-- columns by position, so inserting a new column in the middle renames
-- the ones after it (Postgres error 42P16). Everything else is
-- byte-identical to the migration-54 definition.
--
-- RUN ORDER: this migration first, then merge + deploy the code branch,
-- then run second-row-translations-2026-11-28.sql (the '#2' translation
-- rows, which only resolve once the code reads them).

create or replace view public_positions as
select p.id, p.candidate_id, p.issue_id,
       p.summary_short, p.summary_bullets,
       p.verbatim_quote, p.source_url, p.source_title, p.source_type, p.source_date,
       p.no_public_position, p.reviewed_at,
       i.name as issue_name, i.slug as issue_slug, i.sort_order as issue_sort,
       p.is_conflicting,
       p.source_extent,
       p.confidence,
       p.summary_locale, p.verbatim_quote_locale,
       p.created_at
from   positions p
join   issues i on i.id = p.issue_id
where  p.status = 'published';

-- The view keeps its existing grants under CREATE OR REPLACE, but
-- state the public read explicitly so it holds either way.
grant select on public.public_positions to anon, authenticated;

-- Verify: the view now exposes created_at (expect 1 row).
select column_name
from information_schema.columns
where table_schema = 'public'
  and table_name = 'public_positions'
  and column_name = 'created_at';
