#!/bin/bash
# OpenObserve v1.2.0, native darwin-arm64 release binary, sqlite metadata.
#
#   ./start.sh false   # during the backfill: compaction off
#   ./start.sh true    # afterwards: restart with compaction on, then wait to settle
#
# Expects the binary at ./openobserve and keeps its data in ./data.
COMPACT="${1:-false}"
cd "$(dirname "$0")"
ZO_ROOT_USER_EMAIL=root@example.com ZO_ROOT_USER_PASSWORD='Complexpass#123' \
ZO_DATA_DIR="$PWD/data/" ZO_HTTP_ADDR=0.0.0.0 ZO_HTTP_PORT=5080 \
ZO_PROMETHEUS_ENABLED=true ZO_PROMETHEUS_HA_CLUSTER=prometheus ZO_PROMETHEUS_HA_REPLICA=prometheus_replica \
RUST_LOG=info,config::axum=warn,tantivy=warn \
ZO_METRICS_MAX_SERIES_RESPONSE=40000 ZO_METRICS_MAX_POINTS_PER_SERIES=10000000 \
ZO_RESULT_CACHE_ENABLED=false ZO_METRICS_BLOCKS_CACHE_MAX_SIZE=2048 \
ZO_COMPACT_DELETE_FILES_DELAY_MINUTES=10 ZO_MAX_FILE_RETENTION_TIME=60 \
ZO_COMPACT_ENABLED="$COMPACT" ZO_INGEST_ALLOWED_UPTO=8760 \
exec ./openobserve >> openobserve.log 2>&1
