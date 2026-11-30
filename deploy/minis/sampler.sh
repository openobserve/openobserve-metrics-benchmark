#!/bin/bash
# Resource sampler for the benchmark. usage: sampler.sh <server-process-name> <out.csv> <data-dir> [interval_s]
# One CSV row per interval: unix time, server pid/rss/cputime/pcpu, load generator pid/rss/cputime, data dir KiB (every 6th row).
pat="$1"; out="$2"; dir="$3"; iv="${4:-5}"
echo "ts,srv_pid,srv_rss_kb,srv_cputime,srv_pcpu,gen_pid,gen_rss_kb,gen_cputime,data_kb" > "$out"
i=0
while true; do
  ts=$(date +%s)
  sp=$(pgrep -x "$pat" | head -1); gp=$(pgrep -x fake-webserver | head -1)
  s="," ; g=","
  [ -n "$sp" ] && s=$(ps -o rss=,time=,pcpu= -p "$sp" | awk '{print $1","$2","$3}')
  [ -n "$gp" ] && g=$(ps -o rss=,time= -p "$gp" | awk '{print $1","$2}')
  d=""; (( i % 6 == 0 )) && d=$(du -sk "$dir" 2>/dev/null | awk '{print $1}')
  echo "$ts,$sp,${s:-,,},$gp,${g:-,},$d" >> "$out"
  i=$((i+1)); sleep "$iv"
done
