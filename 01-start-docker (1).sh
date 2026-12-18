#!/bin/bash
cd "$(dirname "$0")/.."; source scripts/lib.sh
N=${1:-5}; URL=http://localhost:8080/health
OUT_A=hasil/start-docker.csv; OUT_B=hasil/start-docker-cold.csv

docker compose up -d >/dev/null 2>&1
wait_health $URL

echo "== A. stop -> start (ms sampai /health OK) =="
echo "run,ms" > $OUT_A
for i in $(seq 1 $N); do
  docker compose stop >/dev/null 2>&1
  t0=$(now_ms)
  docker compose start >/dev/null 2>&1
  wait_health $URL
  t1=$(now_ms)
  echo "run $i: $((t1-t0)) ms"; echo "$i,$((t1-t0))" >> $OUT_A
done
awk -F, 'NR>1{s+=$2;n++} END{printf "Rata-rata A: %.0f ms (n=%d)\n", s/n, n}' $OUT_A

echo; echo "== B. down -> up -d (ms sampai /health OK) =="
echo "run,ms" > $OUT_B
for i in $(seq 1 $N); do
  docker compose down >/dev/null 2>&1
  t0=$(now_ms)
  docker compose up -d >/dev/null 2>&1
  wait_health $URL
  t1=$(now_ms)
  echo "run $i: $((t1-t0)) ms"; echo "$i,$((t1-t0))" >> $OUT_B
done
awk -F, 'NR>1{s+=$2;n++} END{printf "Rata-rata B: %.0f ms (n=%d)\n", s/n, n}' $OUT_B
