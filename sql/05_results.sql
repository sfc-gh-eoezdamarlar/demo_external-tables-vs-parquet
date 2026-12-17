-- 05 Results: performance per query + estimated compute cost
USE ROLE <% ROLE %>;
USE WAREHOUSE <% WAREHOUSE %>;
USE SCHEMA <% DATABASE %>.<% SCHEMA %>;

-- Credits/hour for standard warehouses
SET credits_per_hour = (SELECT DECODE(UPPER(REPLACE('<% WAREHOUSE_SIZE %>', '-', '')),
  'XSMALL',1,'SMALL',2,'MEDIUM',4,'LARGE',8,'XLARGE',16,'XXLARGE',32,1));

CREATE OR REPLACE TABLE bench_results AS
SELECT SPLIT_PART(query_tag, '|', 2) AS phase,
       SPLIT_PART(query_tag, '|', 3) AS target,
       SPLIT_PART(query_tag, '|', 4) AS query_name,
       TRY_TO_NUMBER(SPLIT_PART(query_tag, '|', 5)) AS run,
       query_id, query_type, start_time, total_elapsed_time AS elapsed_ms, compilation_time AS compile_ms,
       execution_time AS exec_ms, bytes_scanned, rows_produced
FROM TABLE(INFORMATION_SCHEMA.QUERY_HISTORY_BY_WAREHOUSE(
       WAREHOUSE_NAME => '<% WAREHOUSE %>', RESULT_LIMIT => 10000))
WHERE query_tag LIKE 'ETVSPD|%'
  AND execution_status = 'SUCCESS'
  AND query_type NOT IN ('ALTER_SESSION', 'UNKNOWN')
QUALIFY start_time >= MAX(IFF(query_type = 'CREATE_EXTERNAL_TABLE', start_time, NULL)) OVER (); -- latest run only

-- Per query: cold (run 1) vs warm (avg of later runs)
SELECT query_name, target,
       MAX(IFF(run = 1, elapsed_ms, NULL))           AS cold_ms,
       ROUND(AVG(IFF(run > 1, elapsed_ms, NULL)))    AS warm_avg_ms,
       ROUND(AVG(compile_ms))                        AS compile_ms,
       ROUND(AVG(bytes_scanned)/POWER(1024,2), 1)    AS mb_scanned
FROM bench_results WHERE phase = 'BENCH'
GROUP BY 1, 2 ORDER BY 1, 2;

-- Totals and estimated warehouse credits (exec time x warehouse rate; excludes idle/min-billing)
SELECT target,
       COUNT(*)                                         AS queries,
       ROUND(SUM(elapsed_ms)/1000, 1)                   AS total_elapsed_s,
       ROUND(SUM(bytes_scanned)/POWER(1024,3), 2)       AS gb_scanned,
       ROUND(SUM(exec_ms)/3600000 * $credits_per_hour, 5) AS est_credits
FROM bench_results WHERE phase = 'BENCH'
GROUP BY 1 ORDER BY 1;

-- One-off setup cost (create + refresh / file registration)
SELECT target, query_type, ROUND(elapsed_ms/1000, 1) AS elapsed_s,
       ROUND(exec_ms/3600000 * $credits_per_hour, 5) AS est_wh_credits
FROM bench_results WHERE phase = 'SETUP' ORDER BY 1;

-- Note: Parquet Direct data registration is billed at 0.35 credits/TB added
-- (SNOWFLAKE.ACCOUNT_USAGE.ICEBERG_DATA_REGISTRATION_HISTORY, up to ~3h latency);
-- external table refresh/auto-refresh shows in AUTO_REFRESH_REGISTRATION_HISTORY.
