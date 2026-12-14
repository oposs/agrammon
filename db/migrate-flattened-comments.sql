-- Comments on flattened options (#431 follow-up). Idempotent.
--
-- Percentages of a flattened input live in the `flattened` table, but a
-- comment on one of its option rows had nowhere to go: the GUI stored it
-- as a plain data row named `<marker var>#flat#<option key>` (value NULL).
-- On load such a row was applied over the option's percentage and blanked
-- it in the GUI. Option comments now live in `flattened_comments`, aligned
-- with `flattened_options`.
--
-- This migration
--   1. adds the column,
--   2. moves non-empty comments from the `#flat#` rows into it,
--   3. deletes all `#flat#` data rows (their values were never used: the
--      simulation reads the `flattened` table only).
--
-- Take a pg_dump backup before running on production.
BEGIN;

ALTER TABLE flattened ADD COLUMN IF NOT EXISTS flattened_comments text[];

DO $migrate$
DECLARE
    n_moved   integer;
    n_lost    integer;
    n_deleted integer;
BEGIN
    -- 2. One comments array per flattened row that has at least one
    --    commented `#flat#` row, built in option order.
    UPDATE flattened f
       SET flattened_comments = sub.comments
      FROM (
            SELECT f2.flattened_id,
                   array_agg(c.cmt ORDER BY o.ord) AS comments
              FROM flattened f2
              JOIN data m ON m.data_id = f2.flattened_var
             CROSS JOIN LATERAL unnest(f2.flattened_options) WITH ORDINALITY AS o(key, ord)
              LEFT JOIN LATERAL (
                    SELECT NULLIF(s.data_comment, '') AS cmt
                      FROM data s
                     WHERE s.data_dataset = m.data_dataset
                       AND s.data_instance_id IS NOT DISTINCT FROM m.data_instance_id
                       AND s.data_var = m.data_var || '#flat#' || o.key
                     LIMIT 1
              ) c ON true
             GROUP BY f2.flattened_id
            HAVING bool_or(c.cmt IS NOT NULL)
           ) sub
     WHERE f.flattened_id = sub.flattened_id
       AND f.flattened_comments IS NULL;
    GET DIAGNOSTICS n_moved = ROW_COUNT;

    -- Comments that found no flattened option to attach to (no marker,
    -- or the option key is no longer in the distribution).
    SELECT count(*) INTO n_lost
      FROM data s
     WHERE s.data_var LIKE '%#flat#%'
       AND NULLIF(s.data_comment, '') IS NOT NULL
       AND NOT EXISTS (
            SELECT 1
              FROM data m
              JOIN flattened f ON f.flattened_var = m.data_id
             WHERE m.data_dataset = s.data_dataset
               AND m.data_instance_id IS NOT DISTINCT FROM s.data_instance_id
               AND m.data_var = split_part(s.data_var, '#flat#', 1)
               AND split_part(s.data_var, '#flat#', 2) = ANY (f.flattened_options));

    -- 3. Drop the stray rows.
    DELETE FROM data WHERE data_var LIKE '%#flat#%';
    GET DIAGNOSTICS n_deleted = ROW_COUNT;

    RAISE NOTICE 'flattened rows given comments: %, unattachable comments dropped: %, #flat# rows deleted: %',
                 n_moved, n_lost, n_deleted;
END $migrate$;

COMMIT;
