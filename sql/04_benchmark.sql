-- 04 Benchmark: same queries against EXTERNAL TABLE and PARQUET DIRECT
-- Result cache off; warehouse suspended between targets to drop the local disk cache.
-- Each query is tagged ETVSPD|BENCH|<target>|<query>|<run> for analysis in 05.
USE ROLE <% ROLE %>;
USE WAREHOUSE <% WAREHOUSE %>;
USE SCHEMA <% DATABASE %>.<% SCHEMA %>;
ALTER SESSION SET USE_CACHED_RESULT = FALSE;

CREATE OR REPLACE PROCEDURE run_bench(target VARCHAR, tbl VARCHAR, runs INT)
RETURNS VARCHAR
LANGUAGE SQL
EXECUTE AS CALLER
AS
$$
DECLARE
  qnames ARRAY := ARRAY_CONSTRUCT('Q1_FULL_AGG', 'Q2_PARTITION_WEEK', 'Q3_POINT_LOOKUP', 'Q4_TOP_PRODUCTS_MONTH', 'Q5_COUNT');
  qsql   ARRAY := ARRAY_CONSTRUCT(
    'SELECT channel, COUNT(*), SUM(amount), AVG(discount) FROM ' || :tbl || ' GROUP BY 1',
    'SELECT store_id, SUM(amount) FROM ' || :tbl || ' WHERE event_date BETWEEN ''2026-03-01'' AND ''2026-03-07'' GROUP BY 1',
    'SELECT * FROM ' || :tbl || ' WHERE customer_id = 424242',
    'SELECT product_id, SUM(quantity) q FROM ' || :tbl || ' WHERE event_date >= ''2026-05-01'' AND event_date < ''2026-06-01'' GROUP BY 1 ORDER BY q DESC LIMIT 10',
    'SELECT COUNT(*) FROM ' || :tbl);
  stmt VARCHAR;
BEGIN
  FOR r IN 1 TO runs DO
    FOR i IN 0 TO ARRAY_SIZE(:qnames) - 1 DO
      stmt := 'ALTER SESSION SET QUERY_TAG = ''ETVSPD|BENCH|' || :target || '|' || qnames[i]::VARCHAR || '|' || r || '''';
      EXECUTE IMMEDIATE :stmt;
      EXECUTE IMMEDIATE qsql[i]::VARCHAR;
    END FOR;
  END FOR;
  ALTER SESSION UNSET QUERY_TAG;
  RETURN 'done ' || :target;
END;
$$;

EXECUTE IMMEDIATE $$ BEGIN ALTER WAREHOUSE <% WAREHOUSE %> SUSPEND; EXCEPTION WHEN OTHER THEN RETURN 'already suspended'; END; $$;
CALL run_bench('EXTERNAL_TABLE', 'sales_ext', <% RUNS %>);

EXECUTE IMMEDIATE $$ BEGIN ALTER WAREHOUSE <% WAREHOUSE %> SUSPEND; EXCEPTION WHEN OTHER THEN RETURN 'already suspended'; END; $$;
CALL run_bench('PARQUET_DIRECT', 'sales_pd', <% RUNS %>);

EXECUTE IMMEDIATE $$ BEGIN ALTER WAREHOUSE <% WAREHOUSE %> SUSPEND; EXCEPTION WHEN OTHER THEN RETURN 'already suspended'; END; $$;
