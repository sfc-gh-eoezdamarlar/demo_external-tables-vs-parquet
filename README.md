# External Tables vs Parquet Direct — cost & performance demo

Compares querying the **same Hive-partitioned Parquet files on S3** through:

1. **External table** (`CREATE EXTERNAL TABLE`, partition column parsed from the path)
2. **Parquet Direct** — read-only Iceberg table over plain Parquet
   ([docs](https://docs.snowflake.com/en/user-guide/tables-iceberg-parquet-direct))

Synthetic data is generated in Snowflake and unloaded to your bucket, so no local tooling beyond the
[Snowflake CLI](https://docs.snowflake.com/en/developer-guide/snowflake-cli/index) is needed.

## Prerequisites

- A storage integration with read/write on the bucket (used by the stage)
- An external volume whose `STORAGE_BASE_URL` is the parent of the data folder (used by Parquet Direct)
- A role that can create a warehouse, database, and catalog integration

## Run

```bash
cp config.env.example config.env   # fill in your connection, integration, volume, bucket
./run.sh                           # 00 setup → 01 data → 02 ext table → 03 parquet direct → 04 bench → 05 results
./run.sh 99                        # cleanup (drops DB/warehouse/catalog integration, removes S3 files)
```

`config.env` is gitignored; all account-specific values are injected with `snow sql -D` templating (`<% VAR %>`).

| Step | File | What |
|---|---|---|
| 00 | `sql/00_setup.sql` | Warehouse, DB, schema, stage, `TABLE_FORMAT = HIVE` catalog integration |
| 01 | `sql/01_generate_data.sql` | 40M synthetic sales rows → `event_date=YYYY-MM-DD/` parquet (180 days) |
| 02 | `sql/02_external_table.sql` | External table + refresh |
| 03 | `sql/03_parquet_direct.sql` | Parquet Direct table (schema + partitions inferred) |
| 04 | `sql/04_benchmark.sql` | 5 queries × N runs per target, result cache off, warehouse suspended between targets |
| 05 | `sql/05_results.sql` | Cold/warm latency, bytes scanned, estimated credits, setup cost |

## Sample results (XS warehouse, 40M rows, 2.16 GB parquet, 180 files)

| Query | External table cold / warm (ms) | Parquet Direct cold / warm (ms) | Speed-up (warm) |
|---|---|---|---|
| Q1 full aggregation | 5,182 / 3,624 | 619 / 260 | ~14x |
| Q2 one week (partition pruned) | 293 / 292 | 138 / 110 | ~2.7x |
| Q3 point lookup on non-partition column | 19,921 / 19,533 | 623 / 264 | ~74x |
| Q4 top products, one month | 736 / 755 | 245 / 151 | ~5x |
| Q5 `COUNT(*)` | 1,437 / 1,267 | 51 / 53 | ~24x (metadata only) |

| Target | 15 queries total elapsed | Est. warehouse credits |
|---|---|---|
| External table | 78.5 s | 0.0214 |
| Parquet Direct | 3.4 s | 0.0007 |

Setup: external table create + refresh ≈ 1.3 s; Parquet Direct create (registers all files) ≈ 3.5 s,
plus data registration billed at 0.35 credits/TB added (≈ 0.0008 credits for this dataset).

Notes
- Credits are estimated as execution time × warehouse rate; they ignore the 60 s minimum and idle time.
- `INFORMATION_SCHEMA.QUERY_HISTORY` reports 0 bytes scanned for external tables; compare those in Query Profile.
- Parquet Direct is read-only and in open preview; refresh it (or enable auto-refresh) when files change.
