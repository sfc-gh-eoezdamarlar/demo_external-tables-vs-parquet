#!/usr/bin/env bash
# Usage: ./run.sh [step ...]   e.g. ./run.sh 00 01 02 03 04 05   (default: all except cleanup)
set -euo pipefail
cd "$(dirname "$0")"

[[ -f config.env ]] || { echo "config.env missing - copy config.env.example"; exit 1; }
set -a; source config.env; set +a

VARS=(ROLE WAREHOUSE WAREHOUSE_SIZE DATABASE SCHEMA STORAGE_INTEGRATION EXTERNAL_VOLUME S3_BASE_URL DATA_PREFIX ROW_COUNT RUNS MAX_FILE_SIZE)
DARGS=()
for v in "${VARS[@]}"; do DARGS+=(-D "$v=${!v}"); done

STEPS=("$@")
[[ ${#STEPS[@]} -eq 0 ]] && STEPS=(00 01 02 03 04 05)

mkdir -p results
for s in "${STEPS[@]}"; do
  f=$(ls sql/${s}_*.sql)
  echo "=== $f"
  snow sql -c "$SNOW_CONNECTION" -f "$f" "${DARGS[@]}" | tee "results/${s}.txt"
done
