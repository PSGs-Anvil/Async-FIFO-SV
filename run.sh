#!/usr/bin/env bash
set -euo pipefail
verilator --binary --timing -j 2 -Wno-fatal --top-module fifo_tb async_fifo_8x8.v fifo_tb.sv
for clocks in "5 7" "7 5" "5 5" "3 8"; do
    read -r w r <<< "$clocks"
    results=()
    for seed in 23 91 417; do
        echo "WH=$w RH=$r SEED=$seed"
        obj_dir/Vfifo_tb +WH=$w +RH=$r +verilator+seed+$seed | tee fifo.log
        grep -q '^PASS ' fifo.log
        results+=("$(grep '^PASS ' fifo.log)")
    done
    [[ $(printf '%s\n' "${results[@]}" | sort -u | wc -l) -eq 3 ]] || exit 1
done
