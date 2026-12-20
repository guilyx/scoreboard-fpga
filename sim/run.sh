#!/usr/bin/env bash
# Analyse every source with GHDL and run every self-checking testbench.
# Usage: sim/run.sh [--std=93|08] [--waves]   (waves go to build/<tb>.vcd)
# Run a subset with TBS, e.g.: TBS=counter_tb sim/run.sh --waves
# (skip --waves for FDIV_tb and main_chronometer_tb: millions of cycles)
set -euo pipefail
cd "$(dirname "$0")/.."

STD=93
WAVES=0
for arg in "$@"; do
  case "$arg" in
    --std=*) STD="${arg#--std=}" ;;
    --waves) WAVES=1 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

WORK="build/std$STD"
mkdir -p "$WORK"
GHDL=(ghdl)
FLAGS=(--std="$STD" --workdir="$WORK")

# Dependency order: leaves first, then the top, then the testbenches.
SOURCES=(
  SRC/FDIV.vhd SRC/afficheur_7.vhd SRC/counter.vhd SRC/memory.vhd
  SRC/sync2.vhd SRC/debounce.vhd SRC/main_chronometer.vhd
  SRC/tb_pkg.vhd
  SRC/FDIV_tb.vhd SRC/afficheur_7_tb.vhd SRC/counter_tb.vhd SRC/memory_tb.vhd
  SRC/debounce_tb.vhd SRC/main_chronometer_tb.vhd
)
TESTBENCHES=(${TBS:-afficheur_7_tb counter_tb memory_tb debounce_tb FDIV_tb main_chronometer_tb})

for f in "${SOURCES[@]}"; do
  echo "analyse  $f"
  "${GHDL[@]}" -a "${FLAGS[@]}" "$f"
done

fail=0
for tb in "${TESTBENCHES[@]}"; do
  echo "== run  $tb (VHDL-$STD)"
  "${GHDL[@]}" -e "${FLAGS[@]}" "$tb"
  run_opts=(--assert-level=failure)
  if [ "$WAVES" = 1 ]; then run_opts+=(--vcd="build/$tb.vcd"); fi
  if ! "${GHDL[@]}" -r "${FLAGS[@]}" "$tb" "${run_opts[@]}"; then
    echo "!! $tb FAILED"
    fail=1
  fi
done
exit "$fail"
