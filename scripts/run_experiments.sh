#!/usr/bin/env bash
# Runs the E1/E2 experiments: both policies at four auxiliary index sizes.
# Every final index is checked against a naive reference index.
#
#   usage: scripts/run_experiments.sh [corpus.txt] [results_dir]
#
# Writes dynamic.csv, traces/trace_*.csv and logs/{build,verify}_*.txt.
# Configurations run one at a time on purpose: the wall-clock column would be
# meaningless otherwise.
set -euo pipefail
cd "$(dirname "$0")/.."

CORPUS=${1:-data/corpus_50k.txt}
OUT=${2:-results}
B=build
[ -d build/Release ] && B=build/Release      # multi-config generators (MSVC)

if [ ! -f "$CORPUS" ]; then
  echo "generating $CORPUS"
  "$B/gen_corpus" "$CORPUS" 50000
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT/traces" "$OUT/logs"

CSV="$OUT/dynamic.csv"
echo "mode,n,flushes,merges,max_disk_indexes,postings_written,postings_written_with_finalize,write_amplification,seconds" > "$CSV"
for MODE in aux log; do
  for N in 50000 100000 200000 400000; do
    LABEL="${MODE}_$N"
    LOG="$OUT/logs/build_$LABEL.txt"
    echo "running $LABEL"
    "$B/build_dynamic" "$MODE" "$CORPUS" "$WORK/dyn" "$N" "$WORK/final" \
      --trace "$OUT/traces/trace_$LABEL.csv" | tr -d '\r' > "$LOG"
    "$B/verify" "$CORPUS" "$WORK/final" | tr -d '\r' | tee "$OUT/logs/verify_$LABEL.txt"

    last() { awk -v k="$1" 'index($0, k) == 1 { gsub(/\)/, ""); print $NF }' "$LOG"; }
    written=$(awk '/^postings_written/ { print $2 }' "$LOG")
    echo "$MODE,$N,$(last flushes),$(last merges),$(last max_disk_indexes),$written,$(last postings_written),$(last write_amplification),$(last seconds)" >> "$CSV"
  done
done
echo "done:"
cat "$CSV"
