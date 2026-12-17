-- 01 Generate synthetic sales data and unload as Hive-partitioned parquet to S3
USE ROLE <% ROLE %>;
USE WAREHOUSE <% WAREHOUSE %>;
USE SCHEMA <% DATABASE %>.<% SCHEMA %>;

-- Start from an empty folder so reruns don't duplicate data
REMOVE @sales_stage;

CREATE OR REPLACE TRANSIENT TABLE sales_src AS
SELECT
    SEQ8()::NUMBER(18,0)                                            AS order_id,
    DATEADD(second, UNIFORM(0, 180*86400 - 1, RANDOM()), '2026-01-01'::TIMESTAMP_NTZ) AS event_ts,
    UNIFORM(1, 1000000, RANDOM())::NUMBER(18,0)                     AS customer_id,
    UNIFORM(1, 50000, RANDOM())::NUMBER(18,0)                       AS product_id,
    UNIFORM(1, 500, RANDOM())::NUMBER(9,0)                          AS store_id,
    DECODE(UNIFORM(1, 4, RANDOM()), 1,'web', 2,'app', 3,'store', 'partner') AS channel,
    UNIFORM(1, 10, RANDOM())::NUMBER(9,0)                           AS quantity,
    UNIFORM(100, 50000, RANDOM())::NUMBER(10,2) / 100               AS unit_price,
    UNIFORM(0, 30, RANDOM())::NUMBER(4,2) / 100                     AS discount,
    RANDSTR(24, RANDOM())                                           AS note
FROM TABLE(GENERATOR(ROWCOUNT => <% ROW_COUNT %>));

-- Hive-style layout: .../event_date=2026-01-01/data_*.parquet
COPY INTO @sales_stage
FROM (
    SELECT order_id, event_ts, customer_id, product_id, store_id, channel,
           quantity, unit_price, discount,
           (quantity * unit_price * (1 - discount))::NUMBER(12,2) AS amount,
           note
    FROM sales_src
)
PARTITION BY ('event_date=' || TO_VARCHAR(event_ts::DATE, 'YYYY-MM-DD'))
FILE_FORMAT = (TYPE = PARQUET)
HEADER = TRUE
MAX_FILE_SIZE = <% MAX_FILE_SIZE %>;

DROP TABLE sales_src;

LIST @sales_stage;
SELECT COUNT(*) AS files, ROUND(SUM("size")/POWER(1024,3), 2) AS gb FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
