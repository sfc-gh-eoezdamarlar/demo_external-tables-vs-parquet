-- 03 Parquet Direct: read-only Iceberg table registered over the same parquet files
-- Docs: https://docs.snowflake.com/en/user-guide/tables-iceberg-parquet-direct
USE ROLE <% ROLE %>;
USE WAREHOUSE <% WAREHOUSE %>;
USE SCHEMA <% DATABASE %>.<% SCHEMA %>;

ALTER SESSION SET QUERY_TAG = 'ETVSPD|SETUP|PARQUET_DIRECT';

-- Schema and event_date partition column are inferred from the files / Hive paths
CREATE OR REPLACE ICEBERG TABLE sales_pd
  EXTERNAL_VOLUME = '<% EXTERNAL_VOLUME %>'
  CATALOG = '<% DATABASE %>_HIVE_CAT'
  BASE_LOCATION = '<% DATA_PREFIX %>'
  ENABLE_SCHEMA_EVOLUTION = TRUE;

ALTER SESSION UNSET QUERY_TAG;
DESCRIBE ICEBERG TABLE sales_pd;
SELECT COUNT(*) AS rows_pd FROM sales_pd;
