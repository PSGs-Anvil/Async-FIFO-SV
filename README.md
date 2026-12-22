# Checking an asynchronous FIFO in SystemVerilog

The ninth write is the first thing to look at. With the reader stopped, eight bytes fit. The next write must leave the write pointer alone. After the reader takes a byte, the writer still sees `full` until the new read pointer crosses into its clock domain.

The [testbench](fifo_tb.sv) keeps a queue of accepted writes. Each accepted read removes the oldest byte and checks the registered output 1 ps after the clock edge. On other read clocks the output must hold. The pointer checks run in the source domains because the slower clock can skip Gray values.

## Run

With Verilator 5 and a C++ compiler, run `bash run.sh`. The script tries seeds 23, 91 and 417 for each pair of clock periods below. [View the run logs](https://github.com/PSGs-Anvil/Async-FIFO-SV/actions).

| Write / read period | What it exercises |
| --- | --- |
| 10 / 14 ns | Writer outruns reader |
| 14 / 10 ns | Reader catches up |
| 10 / 10 ns | Coincident rising edges |
| 6 / 16 ns | Sustained pressure at full |

Each run fills and drains the FIFO, resets with five bytes still queued, then drives 1,200 randomized cycles on each port. After the final drain, accepted writes must equal reads plus those five discarded bytes. The overlap count records accepted reads while write enable is high.

For a single run in Questa, use `vlib work`, `vlog -sv async_fifo_8x8.v fifo_tb.sv` and `vsim -c -sv_seed 23 fifo_tb +WH=5 +RH=7 -do "run -all; quit -f"`. WH and RH are half periods in ns.

## Source and limits

The [original 8×8 RTL](https://github.com/PSGs-Anvil/verilog-fifo/blob/main/async_fifo_8x8.v) is unchanged. Simulation checks digital behavior. Metastability, physical skew and timing constraints still need a separate CDC and timing review.
