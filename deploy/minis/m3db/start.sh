#!/bin/bash
# m3dbnode v1.6.0, built from the tag (4fc419f), single node with the
# coordinator and etcd embedded. macOS caps a process at 92,160 open files;
# 16 shards stay under it, 64 do not.
cd "$(dirname "$0")"
ulimit -n 90000
exec ./m3dbnode -f ./m3dbnode.yml >> m3dbnode.log 2>&1
