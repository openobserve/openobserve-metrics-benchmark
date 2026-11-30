#!/bin/bash
# The published backfill, sent to one system on this box.
#
#   ./backfill.sh <remote-write-url>
#
# Run it from the directory holding a native fake-webserver build at the v5
# commit (0730a5c). The URLs used for this round:
#   OpenObserve  http://root%40example.com:Complexpass%23123@localhost:5080/api/default/prometheus/api/v1/write
#   M3DB         http://localhost:7201/api/v1/prom/remote/write
#   GreptimeDB   http://localhost:4000/v1/prometheus/write
date -u +"start %FT%TZ"
./fake-webserver -num-nodes=14 -node-name=fake-webserver \
 -backfill-start=2026-09-28T03:00:00Z -backfill-step=15s -backfill-hours=7 -backfill-seed=1 \
 -backfill-labels="job=fake-webserver,instance=10.0.0.1:8080,app=fake-webserver,pod_template_hash=5d4b8c7f9d,namespace=perf-fakeserver,pod=backfill,node=mini1" \
 -backfill-encoders=4 -backfill-senders=4 -backfill-progress=30s \
 "-remote-write=$1"
echo "exit $?"; date -u +"end %FT%TZ"
