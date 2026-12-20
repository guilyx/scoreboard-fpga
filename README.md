# Scoreboard on FPGA

A 00.00 to 99.99 s chronometer in VHDL, with up/down counting, a preset, and eight lap memories shown on four 7-segment displays. Built in 2018 on an Altera Cyclone V in Quartus; refreshed in 2026 so it simulates with open-source GHDL and checks itself.

[![CI](https://github.com/guilyx/scoreboard-fpga/actions/workflows/ci.yml/badge.svg)](https://github.com/guilyx/scoreboard-fpga/actions/workflows/ci.yml)
[![VHDL](https://img.shields.io/badge/VHDL-93%20%7C%202008-8b95f0?style=flat)](sim/run.sh)
[![Simulator: GHDL](https://img.shields.io/badge/sim-GHDL-8b95f0?style=flat)](https://github.com/ghdl/ghdl)
[![License: BSD-3](https://img.shields.io/badge/license-BSD--3-8b95f0?style=flat)](LICENSE)

![counter_tb waveform rendered from GHDL's VCD: one BCD decade counting up with wrap and carry, holding, counting down, loading and resetting](docs/counter_tb_wave.png)

## Learn from this project

**[docs/LEARNING.md](docs/LEARNING.md)**: synchronous design, clock enables vs divided clocks, BCD and 7-segment, debouncing, metastability, reset strategy, self-checking testbenches and constraints, with flashcards and FPGA interview questions.

## How it works

```
50 MHz ─► FDIV ─► TICK10MS ─► counter ─► counter ─► counter ─► counter    (BCD decades)
                     (enable)   1/100 s    1/10 s     1 s        10 s
                                   │          │          │          │
buttons ─► sync2 / debounce ─►  memory ×4 (8 laps each)  ─►  afficheur_7 ×4 ─► DISP_1..4
```

Everything runs on the one 50 MHz clock. `FDIV` only makes one-cycle *enable* pulses.

| File | What it is |
| :--- | :--- |
| `SRC/FDIV.vhd` | Tick generator: 1 µs, 10 µs, 1 ms, 10 ms, 1 s enables (generic `FCLK`) |
| `SRC/counter.vhd` | One BCD decade, up/down, synchronous load, ripple-carry out |
| `SRC/memory.vhd` | Lap memory for one digit: 8 slots, store while running, recall when stopped |
| `SRC/afficheur_7.vhd` | BCD to 7-segment, active low, `gfedcba` |
| `SRC/sync2.vhd`, `SRC/debounce.vhd` | 2-flop synchronizer, button debouncer |
| `SRC/main_chronometer.vhd` | Top level |
| `SRC/*_tb.vhd` | Self-checking testbenches |
| `constraints/main_chronometer.sdc` | Clock constraint for Quartus |

**Controls** (`main_chronometer` ports): `ON_OFF` runs/stops, `UP_DOWN` counts down when high, `LOADN` low loads the `PRESET` generic, `MEM` (active-low button) stores a lap while running and steps through the laps when stopped, `RAZN` (active low) resets.

## Simulate it

You need [GHDL](https://github.com/ghdl/ghdl) (`sudo apt-get install ghdl`).

```bash
sim/run.sh                 # analyse everything, run all testbenches (VHDL-93)
sim/run.sh --std=08        # same in VHDL-2008
TBS=counter_tb sim/run.sh --waves      # also write build/counter_tb.vcd
python3 tools/vcd2png.py build/counter_tb.vcd wave.png --signals h,cet,s,carry
```

Every testbench checks itself and ends with `PASS` or `FAIL`; CI runs them all on each push.

| Testbench | Checks |
| :--- | :--- |
| `afficheur_7_tb` | All 16 codes against an independent segment table |
| `counter_tb` | Up/down wrap, carry, hold, load, clamp, async reset, against a model |
| `memory_tb` | Laps stored while running, recalled in order when stopped |
| `debounce_tb` | Glitch rejected, bouncing press gives exactly one pulse |
| `FDIV_tb` | Exact period of every tick at 50 MHz and 1 MHz |
| `main_chronometer_tb` | 1.5 s counted one hundredth at a time, laps, preset, count-down through 00.00 |

## On hardware

Open the sources in Quartus, set `main_chronometer` as top, add `constraints/main_chronometer.sdc`, and assign pins for your board in the `.qsf`. The original pin assignments are not in this repo.

## License

[BSD 3-Clause](LICENSE)
