-- 02 External table over the parquet files (partition column parsed from the path)
USE ROLE <% ROLE %>;
USE WAREHOUSE <% WAREHOUSE %>;
USE SCHEMA <% DATABASE %>.<% SCHEMA %>;

ALTER SESSION SET QUERY_TAG = 'ETVSPD|SETUP|EXTERNAL_TABLE';

CREATE OR REPLACE EXTERNAL TABLE sales_ext (
    event_date  DATE          AS TO_DATE(SPLIT_PART(SPLIT_PART(METADATA$FILENAME, 'event_date=', 2), '/', 1)),
    order_id    NUMBER(18,0)  AS (VALUE:ORDER_ID::NUMBER(18,0)),
    event_ts    TIMESTAMP_NTZ AS (VALUE:EVENT_TS::TIMESTAMP_NTZ),
    customer_id NUMBER(18,0)  AS (VALUE:CUSTOMER_ID::NUMBER(18,0)),
    product_id  NUMBER(18,0)  AS (VALUE:PRODUCT_ID::NUMBER(18,0)),
    store_id    NUMBER(9,0)   AS (VALUE:STORE_ID::NUMBER(9,0)),
    channel     VARCHAR       AS (VALUE:CHANNEL::VARCHAR),
    quantity    NUMBER(9,0)   AS (VALUE:QUANTITY::NUMBER(9,0)),
    unit_price  NUMBER(10,2)  AS (VALUE:UNIT_PRICE::NUMBER(10,2)),
    discount    NUMBER(4,2)   AS (VALUE:DISCOUNT::NUMBER(4,2)),
    amount      NUMBER(12,2)  AS (VALUE:AMOUNT::NUMBER(12,2)),
    note        VARCHAR       AS (VALUE:NOTE::VARCHAR)
)
PARTITION BY (event_date)
LOCATION = @sales_stage
FILE_FORMAT = ff_parquet
AUTO_REFRESH = FALSE;

ALTER EXTERNAL TABLE sales_ext REFRESH;

ALTER SESSION UNSET QUERY_TAG;
SELECT COUNT(*) AS rows_ext FROM sales_ext;
