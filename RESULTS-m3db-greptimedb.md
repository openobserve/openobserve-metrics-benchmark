# Results — OpenObserve, M3DB and GreptimeDB (Mac mini)

2026-11-29 · OpenObserve v1.2.0 against M3DB v1.6.0 and GreptimeDB v1.3.1, on
the same dataset and the same queries as [RESULTS.md](RESULTS.md), each system
running natively on its own Mac mini.

**All latencies are milliseconds of client-observed wall time, median of the
recorded runs**, rounded half up. Bold is the fastest system in that row.

## Headline

On the same 1.34M-series dataset, OpenObserve answers **every one of the 16
cells fastest**:
- **Overall:** geomean 58 ms against GreptimeDB's 4,355 ms, so 1.3% of
  GreptimeDB's latency. GreptimeDB's filtered queries depend on how its
  compaction lays out the files. An earlier load of the same data gave it a
  1,061 ms geomean, or 5.5% — see [below](#greptimedbs-filtered-queries-depend-on-its-file-layout).
- **M3DB:** on the 14 cells it answered, OpenObserve's geomean is 0.73% of
  M3DB's (36 ms against 4,971 ms).
- **The heaviest query:** the histogram over all 1,179,360 bucket series with
  a 6-hour window takes OpenObserve **1.9 s** and GreptimeDB 94 s. M3DB did not
  answer it within 600 s on any request.

Ingest is the closer race:
- **Accepting the data:** OpenObserve took the backfill in **14 m 32 s** at
  2.7 core-seconds per million samples. GreptimeDB took 18 m 17 s at 3.4, and
  M3DB took **4 h 32 m** at about 52.
- **Including compaction:** once OpenObserve's compaction is counted,
  OpenObserve and GreptimeDB spend the same CPU on ingest, about 8,200
  core-seconds each.
- **Storage:** OpenObserve then holds the data in **2.3 GB**, against 5.7 GB for
  M3DB and 8.9 GB for GreptimeDB.

## Conditions

| | |
| --- | --- |
| Hardware | one Mac mini per system, **M6, 12 cores / 24 GB**, internal SSD, macOS 27.0 |
| Limits | none — each system had the whole box (no container, no cgroup). The load generator shared it during ingest only; nothing else ran during the query passes |
| OpenObserve | `openobserve-v1.2.0-darwin-arm64.tar.gz` from downloads.openobserve.ai, native binary, sqlite metadata |
| OpenObserve settings | the published `deploy/openobserve-parquet/values.yaml` env (result cache off, raised metrics query limits, `ZO_MAX_FILE_RETENTION_TIME=60`), plus `ZO_INGEST_ALLOWED_UPTO=8760` to accept 2-month-old samples. Compaction off during the backfill, on afterwards |
| M3DB | `m3dbnode` built from tag `v1.6.0` (`4fc419f`) with Go 1.27, single node with embedded coordinator and etcd |
| M3DB settings | one unaggregated namespace: retention 2160 h, block 2 h, **cold writes on** (the samples are 2 months old). **16 shards**: 64 needed more than the 92,160 open files macOS allows a process. Raised query limits (`maxFetchedSeries` 5M, `maxFetchedDocs` 20M, `maxSamplesPerQuery` 10¹¹), query and fetch timeouts 600 s |
| GreptimeDB | `greptime-darwin-arm64-v1.3.1.tar.gz` from GitHub releases, `standalone`, default metric engine for remote write |
| GreptimeDB settings | defaults, plus HTTP timeout 600 s and body limit 512 MB. It has no series or sample limits to raise |
| Load | `openobserve/fake-webserver` at the `v5` commit (`0730a5c`), built natively: 14 simulated nodes, 7 h at exactly 15 s, seed 1 — the published backfill flags |
| Data | 2026-09-28 03:00–10:00 UTC; queries end at 10:00 UTC (`END_TIME=1790589600`) |
| Windows / step | 30m, 1h, 3h at 15 s; 6h at 30 s |
| Filter | `path="/api/bar"` / `path=~"/api/bar"` |
| Runs | 5 per cell, after one discarded warm-up. **Two back-to-back passes pooled**. M3DB's second pass recorded one run in the 1h, 3h and 6h unfiltered-histogram cells. Each of those requests costs 3.5–12 minutes. |
| Measured from | **the same box, over localhost** — see [How this differs from RESULTS.md](#how-this-differs-from-resultsmd) |
| Resources | server and load generator sampled every 5 s (`ps` RSS and cumulative CPU time); M3DB's ingest every 30 s — see [Resource use](#resource-use) |

## Ingest

Each box ran its own copy of the backfill against localhost. With the same
seed and flags, every box received the same samples.
- **Totals:** each system received **2,218,011,632 samples** in 222,369
  requests, with **0 retries and 0 rejected**.
- **Series:** 1,680 points per series, and 1,338,330 series by the end. The
  count grows during the backfill as the simulated nodes add label sets.
- **Checked afterwards:**
  - OpenObserve held exactly that many: `SUM(records)` over `file_list`.
  - GreptimeDB held exactly that many: `count(*)` on the physical table.
  - M3DB accepted exactly that many: `commitlog_writes_success`
    2,218,011,632, `commitlog_writes_errors` 0, and 222,369 successful
    coordinator remote writes with no 4xx or 5xx. Neither counter counts what
    M3DB stores; the series counts below agree.

| System | Backfill | Rate | Server CPU | per M samples | Peak memory | Disk when the backfill ended | Disk settled |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **OpenObserve** | **14 m 32 s** | **2.54M samples/s** | 6,032 core-s (6.9 cores) | **2.7 core-s** | 6.1 GB | 25.9 GB | **2.29 GB** |
| GreptimeDB | 18 m 17 s | 2.02M samples/s | 7,639 core-s (7.0 cores) | 3.4 core-s | 3.6 GB | 12.8 GB | 8.94 GB |
| M3DB | 4 h 32 m 04 s | 0.136M samples/s | ≈ 115,000 core-s (7.0 cores) | ≈ 52 core-s | 14.4 GB | 11.9 GB | 5.70 GB |

**Durations and rates** are the load generator's own. CPU is summed over the
backfill window from the samples.

**OpenObserve's 25.9 GB at the end of the backfill is uncompacted.**
Compaction was off for the backfill, as in the published procedure, so it held
one-minute files. In normal running it compacts while data arrives. The
settled column is what each system keeps; see [Storage](#storage).

The load generator used 0.5–0.6 cores and 2.0 GB beside OpenObserve and
GreptimeDB.

**How M3DB's CPU was measured.** M3DB's figure is its cumulative CPU time just
after ingest, minus the small amounts spent settling and in the first minutes
of queries. It agrees with integrating its 30-second `ps` readings (114,200
core-s).

**M3DB's rate fell during the backfill.** It started at about 400k samples/s
and spent most of the run between 70k and 200k (median 135k). Its CPU stayed at about 7 cores
throughout.

## Settling

Each system finished its post-ingest work before the first query. Time is
measured from the end of the backfill.

| System | Settled after | Server CPU | Peak memory | What it waited for |
| --- | --- | --- | --- | --- |
| M3DB | ~15 min | ≈ 110–230 core-s (estimated from %CPU readings) | 17.1 GB | cold-write flush: last busy minute 4 min after the backfill, disk stable from 9 min, then 5 more minutes unchanged |
| OpenObserve | 19.6 min | 2,127 core-s | 7.1 GB | `file_list` full after 2.0 min; compaction switched on, merged 2,153 → 495 files in ~5 min, merged-away inputs deleted after `ZO_COMPACT_DELETE_FILES_DELAY_MINUTES=10` |
| GreptimeDB | 24.4 min | 610 core-s | 5.2 GB | own compaction, a periodic memtable flush 14 min after the backfill, then 10 min idle |

**Total CPU to ingest and settle** (adding the two tables above):

| System | Total |
| --- | --- |
| OpenObserve | 8,159 core-s |
| GreptimeDB | 8,249 core-s |
| M3DB | about 115,000 core-s |

OpenObserve's compaction ran after the backfill, as in the published procedure.
GreptimeDB compacts while data is still arriving.

## Cardinality

Verified at `END_TIME` on every system with `bench/cardinality.sh`:

| Metric | Series | Used by |
| --- | --- | --- |
| `codelab_api_request_duration_seconds_bucket` | 1,179,360 | the histogram queries |
| `codelab_api_request_duration_seconds_count` | 45,360 | irate |
| `codelab_api_request_duration_seconds_sum` | 45,360 | |
| `codelab_api_requests_total` | 45,360 | |
| `codelab_api_request_errors_total` | 22,680 | |
| `codelab_api_http_requests_in_progress` | 210 | |
| **total** | **1,338,330** | identical everywhere, and identical to RESULTS.md |

## Results

No restarts during the query passes. The only errors are M3DB's two timeout cells.

| Query | Window | M3DB | GreptimeDB | OpenObserve |
| --- | --- | --- | --- | --- |
| irate | 30m | 1,362 | 75 | **11** |
| | 1h | 1,455 | 495 | **20** |
| | 3h | 2,706 | 1,373 | **45** |
| | 6h | 4,048 | 2,892 | **66** |
| Unfiltered histogram | 30m | 74,245 | 12,764 | **243** |
| | 1h | 219,446 | 18,029 | **464** |
| | 3h | timeout (6/6) | 46,980 | **1,307** |
| | 6h | timeout (6/6) | 94,309 | **1,926** |
| Filtered, equality | 30m | 1,148 | 4,175 | **8** |
| | 1h | 1,781 | 4,205 | **14** |
| | 3h | 2,200 | 4,379 | **36** |
| | 6h | 4,704 | 4,347 | **57** |
| Filtered, regex | 30m | 5,203 | 4,184 | **9** |
| | 1h | 4,627 | 4,224 | **16** |
| | 3h | 4,617 | 4,374 | **41** |
| | 6h | 6,774 | 4,350 | **67** |
| **Geomean, 14 cells** (both timeout cells excluded) | | 4,971 | 2,950 | **36** |
| **Geomean, 16 cells** | | — | 4,355 | **58** |
| vs OpenObserve, 14 cells | | 137× | 82× | **1.00×** |

**M3DB's timeouts.** Every recorded request in its 3h and 6h unfiltered cells
failed:
- **3h:** all returned HTTP 504 *"query timed out in expression evaluation"* at
  600 s.
- **6h:** three failed the same way. The other three never answered and were
  cut off by the client's 700 s limit (`CURL_TIMEOUT`).

**Pass-to-pass agreement:**
- **OpenObserve:** the two passes agree to within 6% or 2 ms in every cell.
- **GreptimeDB:** within 4.1%.
- **M3DB:** varies widely within a cell. Its 6h equality median was 2.0 s in
  one pass and 6.7 s in the other, and in the second pass its 30m unfiltered
  runs ranged from 75 to 221 s. M3DB's medians are therefore the least precise
  figures in this table.

### GreptimeDB's filtered queries depend on its file layout

GreptimeDB answers the filtered histograms in about 4.2 s at every window,
30m included. Its SST manifest and its query profile (`TQL ANALYZE`) show why:
- **File layout:** after compaction, 10 of the data region's 16 SST files each
  span 4.7–6.8 of the 7 hours. A 30-minute window cannot skip them by time.
- **The 30m query:** it selects 12 files holding 1.89B rows (5.9 GB). Its scan
  spends 54 s of CPU across 12 workers to return 3.0M rows.

An earlier load of the same data on the same box, with the same settings,
compacted differently. It answered the 30m and 1h filtered windows in 32–41 ms
and the 3h and 6h windows in 2.7–2.9 s. Its 16-cell geomean was 1,061 ms
against this load's 4,355 ms. That run's files are gone, so its
layout could not be inspected. The likeliest explanation is that its newest
files were narrow in time. A backfill does not guarantee that, and how the
files come out is up to GreptimeDB's compaction. The table above is the second
load, the one with full resource sampling.

## Resource use

Per query pass, all 16 cells. Server process only:

| System | Pass duration | Server CPU | Average cores in use | Peak memory |
| --- | --- | --- | --- | --- |
| **OpenObserve** | **29 s** | **~270 core-s** | ~9.5 (peak 10.7) | 5.5 GB |
| GreptimeDB | 21 min | ~2,550 core-s | 2.0 (peak 2.9) | 6.3 GB |
| M3DB | 69 min (pass 2, single-run wide cells) – 2 h 43 min (pass 1) | ~4,500 core-s (pass 2) | 1.1 (peak 10.4) | 12.2 GB |

OpenObserve spreads a query over most of the 12 cores. GreptimeDB and M3DB use
1–2 of them on average, so most of the box sits idle while their queries run.

## Storage

After settling:

| System | On disk | Of which |
| --- | --- | --- |
| **OpenObserve** | **2.29 GB** | data 1.540 GB + `.midx` (metrics index) 0.673 GB, 495 + 495 files; metadata 10 MB; the rest GeoIP data (61 MB) |
| M3DB | 5.70 GB | filesets 5.4 GB, etcd 0.13 GB, index 17 MB; the other 0.15 GB not broken down |
| GreptimeDB | 8.94 GB | data region 16 SSTs 7.23 GB, index 2.2 MB, manifests 0.3 MB; the other 1.7 GB of the data directory not broken down |

**Peak disk**, from the 30-second samples:
- **OpenObserve: 30.4 GB**, during compaction. It held 25.9 GB of one-minute
  files at the end of the backfill. Merging then added the new files before the
  merged-away inputs were deleted 10 minutes later.
- **GreptimeDB: 16.2 GB**, during its post-backfill flush and compaction. Its
  peak during the backfill itself was 14.8 GB.
- **M3DB: 14.5 GB**, during the backfill.

## How this differs from RESULTS.md

- **Hardware:** an M6 Mac mini on its internal SSD, not an `m7gd.4xlarge`
  under a 12 CPU / 24 GB container limit, and OpenObserve v1.2.0 rather than
  v1.1.1. OpenObserve's unfiltered histogram at 6h takes 1.9 s here and 3.7 s
  on EKS. Compare the systems with each other, not with RESULTS.md.
- **Measured over localhost:** the minis are on Wi-Fi only, and their ping
  jitters 6–97 ms, more than most OpenObserve cells. So each box generated its
  own data and ran its own queries. The query runner (curl + python) is idle
  between requests, and nothing else ran during the passes.
- **The load generator shared each box during ingest.** It used about half a
  core beside OpenObserve and GreptimeDB; it was not sampled on M3DB's box. The rates above are what each
  system sustained on this load, not each system's maximum ingest rate.
- **One load per system reported:** each system is reported from one fresh
  backfill on one box. OpenObserve and GreptimeDB were also loaded once before.
  OpenObserve's earlier load's 16-cell geomean was within 1% of this one's,
  and every cell was within 1 ms or 3%. GreptimeDB's earlier load was not
  close, as described above.

Raw data stays local, like every run (`results/` is gitignored). It includes:
- each box's `raw.csv` per pass;
- M3DB's write counters;
- GreptimeDB's SST manifest;
- the 5-second resource samples and phase markers;
- the load generator's summaries;
- the stored-sample counts;
- GreptimeDB's `TQL ANALYZE` output for the filtered query.

Pass stamps:

| System | Pass 1 | Pass 2 |
| --- | --- | --- |
| OpenObserve | `20261129T155048Z` | `20261129T155117Z` |
| GreptimeDB | `20261129T160008Z` | `20261129T162114Z` |
| M3DB | `20261129T145924Z` | `20261129T174231Z` |

Each system's settings and launch scripts, the backfill and the resource
sampler are in [deploy/minis/](deploy/minis/). To re-run on a box, against
its own system, run this twice back to back:

```bash
SYSTEMS_PROFILE=minis SYSTEMS_FILTER=greptimedb \
END_TIME=1790589600 bench/run-benchmark.sh
```

M3DB's second pass added
`SINGLE_RUN_CELLS="histogram-unfiltered:1h histogram-unfiltered:3h histogram-unfiltered:6h"`.

The medians above pool both passes' `raw.csv` per cell and round half up.
`bench/summarize.py` reads one `raw.csv` at a time, and it rounds half to
even.
