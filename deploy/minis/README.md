# Mac mini round: settings and launch scripts

What each system ran with in the OpenObserve, M3DB and GreptimeDB round,
reported in [RESULTS-m3db-greptimedb.md](../../RESULTS-m3db-greptimedb.md).
Each system ran natively on its own Mac mini, with no container; data paths are
placeholders.

| File | What it is |
| --- | --- |
| `openobserve/start.sh` | OpenObserve v1.2.0 and every setting it ran with. `false` for the backfill, `true` afterwards |
| `m3db/m3dbnode.yml` | m3dbnode v1.6.0 config: raised query limits, 600 s timeouts. The file it extends is `src/dbnode/config/m3dbnode-local-etcd.yml` |
| `m3db/start.sh` | starts m3dbnode with a raised open-file limit |
| `m3db/create-ns.sh` | placement (16 shards) and the `default` namespace with cold writes on; run once after the first start |
| `greptimedb/config.toml` | GreptimeDB v1.3.1 standalone; start it with `greptime standalone start -c config.toml` |
| `backfill.sh` | the published fake-webserver backfill, sent to one system; the remote-write URLs are in its header |
| `sampler.sh` | resource sampler: server and load-generator RSS and CPU time every interval, data-dir size every 6th row |

Order on each box:
1. Start the system. For OpenObserve, run `start.sh false`; for M3DB, also run
   `create-ns.sh`.
2. Start `sampler.sh <process-name> <out.csv> <data-dir> 5` alongside.
3. Run `backfill.sh <url>`.
4. Wait for the system to settle. For OpenObserve, first restart it with
   `start.sh true`. The report says what "settled" meant for each system.
5. Run the query passes as in the report's re-run recipe.
