DROP MATERIALIZED VIEW IF EXISTS mv_errors_by_modules;

CREATE MATERIALIZED VIEW mv_errors_by_modules AS
SELECT d.id AS dictionary_id,
       d.name AS dictionary,
       d.author_id,
       u.name AS author,
       m.id AS module_id,
       m.name AS module,
       COUNT(*) AS attempts,
       SUM(r.errors_count) AS total_errors,
       ROUND(AVG(r.errors_count)::numeric, 2) AS avg_errors
FROM result r
JOIN task t ON t.id = r.task_id
JOIN module m ON m.id = t.module_id
JOIN dictionary d ON d.id = m.dictionary_id
JOIN app_user u ON u.id = d.author_id
GROUP BY d.id, d.name, d.author_id, u.name, m.id, m.name
HAVING SUM(r.errors_count) > 0;

CREATE UNIQUE INDEX idx_mv_errors_by_modules_key
    ON mv_errors_by_modules(dictionary_id, module_id);

CREATE INDEX idx_mv_errors_by_modules_total_errors
    ON mv_errors_by_modules(total_errors DESC);

GRANT SELECT ON mv_errors_by_modules TO app_user_role;

CREATE OR REPLACE FUNCTION refresh_mv_errors_by_modules() RETURNS void AS $$
BEGIN
    REFRESH MATERIALIZED VIEW mv_errors_by_modules;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

REVOKE ALL ON FUNCTION refresh_mv_errors_by_modules() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION refresh_mv_errors_by_modules() TO app_user_role;
