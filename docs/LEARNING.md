# Learning notes: scoreboard-fpga

A 2018 Quartus project for an Altera Cyclone V: a 00.00–99.99 s chronometer with lap memories. It touches most of what a first real FPGA design needs: one clock, enables instead of divided clocks, BCD counters chained by carries, 7-segment decoding, buttons, and testbenches that check themselves. After reading, you should be able to explain every flip-flop in it and say why the 2018 version didn't work on its first try.

## Concept map

```mermaid
flowchart LR
  CLK[50 MHz clock] --> FDIV[FDIV: tick enables]
  FDIV -->|TICK10MS| C1[BCD decade 1/100 s]
  C1 -->|CARRY| C2[1/10 s] -->|CARRY| C3[1 s] -->|CARRY| C4[10 s]
  BTN[buttons and switches] --> SYNC[sync2 / debounce]
  SYNC --> C1
  SYNC --> MEM[memory: 8 laps]
  C1 & C2 & C3 & C4 --> MEM --> SEG[afficheur_7] --> DISP[4 displays]
```

- **Synchronous design**: every register in the design is clocked by `H`, nothing else. See any `rising_edge(H)` in [`SRC/`](../SRC).
- **Clock enables**: [`FDIV.vhd`](../SRC/FDIV.vhd#L76-L82) makes one-cycle ticks; [`main_chronometer.vhd`](../SRC/main_chronometer.vhd#L73) uses `TICK10MS` as the first counter's enable.
- **BCD counters and carry chains**: [`counter.vhd`](../SRC/counter.vhd#L57-L59), wired in [`main_chronometer.vhd`](../SRC/main_chronometer.vhd#L75-L83).
- **7-segment decoding**: [`afficheur_7.vhd`](../SRC/afficheur_7.vhd#L18-L29), a pure `with … select`.
- **Metastability and synchronizers**: [`sync2.vhd`](../SRC/sync2.vhd).
- **Debouncing**: [`debounce.vhd`](../SRC/debounce.vhd), driven by `TICK1MS`.
- **Reset strategy**: asynchronous assert, synchronous release in [`main_chronometer.vhd`](../SRC/main_chronometer.vhd#L44-L55).
- **Self-checking testbenches**: `SRC/*_tb.vhd`, run by [`sim/run.sh`](../sim/run.sh).
- **Constraints**: [`constraints/main_chronometer.sdc`](../constraints/main_chronometer.sdc) (Quartus); Vivado uses XDC for the same job.

## What the 2018 code got wrong

The refresh fixed these. Each one is a classic.

| Bug | Where | Why it matters |
| :--- | :--- | :--- |
| `rising_edge(MEM)` then `if MEM = '0'` | `memory.vhd` | Right after a rising edge MEM is `'1'`: the lap branch could never run. A button was also used as a clock. |
| `OUTPUT <= COUNT` outside the clocked branch | `memory.vhd` | Mixes combinational and registered logic in one process: latches, sim/synth mismatch. |
| `process(H)` around a decoder of `Ecompt` | `afficheur_7.vhd` | Incomplete sensitivity list: simulation only updated on clock edges, synthesis built plain logic. |
| Component names `compteur`, `memoire` vs entities `counter`, `memory` | `main_chronometer.vhd` | Did not elaborate. |
| `DATA1..4` never driven | `main_chronometer.vhd` | `LOADN` loaded `'U'`. Now a `PRESET` generic. |
| `LOADN` only acted when `CET = '1'` | `counter.vhd` | Decades 2–4 are enabled by a carry, which is 0 during a load: only the first digit loaded. |
| Registered `CARRY`, not reset | `counter.vhd` | Next digit stepped one clock late (00.90 → 00.00 → 01.00 for 20 ns) and CARRY was `'U'` after reset. |
| `K`, `I` never reset | `memory.vhd` | `'U' + 1` stays `'U'` in simulation; random start on hardware. |
| No synchronizer or debouncer on switches/buttons | top level | Metastability, and one press recorded as several laps. |

**Open question:** the original board model (DE1-SoC, DE0-CV, …) and its pin file are not in the repo. `MEM` is assumed active low, like the `KEY` buttons on Terasic Cyclone V boards and like the `MEM = '0'` test in the 2018 code. Check your board's manual.

## Flashcards

<details>
<summary><b>Q:</b> What does "synchronous design" mean, in one sentence?</summary>

**A:** Every flip-flop is clocked by the same clock edge, and everything between flip-flops is combinational logic that settles within one period. The timing tool can then check every path against one number (20 ns here, see `constraints/main_chronometer.sdc`).
</details>

<details>
<summary><b>Q:</b> FDIV outputs <code>TICK10MS</code>. Why is it a one-cycle pulse and not a 100 Hz square wave used as a clock?</summary>

**A:** A divided clock is a new clock domain: it comes out of a flip-flop (or LUT) with skew relative to `H`, it doesn't ride the dedicated clock network, and every signal crossing between it and `H` becomes a clock-domain crossing. A one-cycle enable keeps everything on `H`: the counter still clocks at 50 MHz but only *acts* when `CET = '1'` (`counter.vhd`, `elsif CET = '1'`).
</details>

<details>
<summary><b>Q:</b> How many <code>CLK</code> cycles between two <code>TICK1US</code> pulses at 50 MHz, and which line makes it exact?</summary>

**A:** 50. `cnt1US` counts 0..`TICK1US_DIV-1` (0..49) and pulses when it hits 49 (`FDIV.vhd`, `if cnt1US = TICK1US_DIV-1`). Counting 0..N with a compare on N would give N+1 cycles: the classic off-by-one. `FDIV_tb` measures every period.
</details>

<details>
<summary><b>Q:</b> Why is <code>CARRY</code> combinational (<code>CET and terminal count</code>) instead of a register?</summary>

**A:** So the next decade sees its enable during the same clock cycle the current one wraps, and both update on the same edge: 00.99 → 01.00 in one step. With a registered carry, the next digit steps one clock later, so 00.99 → 00.90 → 01.00 shows for one cycle. This is how the 74160 family's ripple-carry output works.
</details>

<details>
<summary><b>Q:</b> What is BCD and why use it here instead of a plain 14-bit binary count of hundredths?</summary>

**A:** Binary-coded decimal: each decimal digit in its own 4-bit field (0000–1001). Each display needs one decimal digit, and BCD gives it directly. A binary count would need a binary-to-BCD converter (divide by 10, or double-dabble) before the decoders.
</details>

<details>
<summary><b>Q:</b> In <code>afficheur_7</code>, why does 0 map to <code>"1000000"</code>?</summary>

**A:** Bits are `gfedcba` and active low (0 = lit, common-anode display). A zero lights a–f and leaves the middle bar g off, so only bit 6 is `'1'`. Codes 10–15 return `"1111111"`: blank.
</details>

<details>
<summary><b>Q:</b> What breaks if a combinational process forgets a signal in its sensitivity list?</summary>

**A:** Simulation only re-evaluates when a listed signal changes, so it behaves like a latch or a register. Synthesis ignores the list and builds plain logic. The 2018 `afficheur_7` had `process(H)` around a case on `Ecompt`: the sim and the chip disagreed. A `with … select` (or `process(all)` in VHDL-2008) avoids it.
</details>

<details>
<summary><b>Q:</b> What is metastability, and how does <code>sync2</code> deal with it?</summary>

**A:** If an input changes inside a flip-flop's setup/hold window, its output can hover between 0 and 1 for an unbounded (but exponentially unlikely) time. `sync2` samples the switch into `meta`, then copies it into `stable` a cycle later: the first flop gets a whole period to resolve before anything uses it. It reduces the failure rate; it can't make it zero.
</details>

<details>
<summary><b>Q:</b> Why can't you just synchronize a push button and use it?</summary>

**A:** Mechanical contacts bounce for a few milliseconds, so one press is many 0/1 transitions, each a clean edge after synchronization. `memory` would store one lap per bounce. `debounce.vhd` only accepts a new level after it has held for `STABLE_TICKS` ms, then emits a single `PRESS` pulse.
</details>

<details>
<summary><b>Q:</b> Why does <code>sync2</code> have a <code>RESET_VALUE</code> generic?</summary>

**A:** During reset its output is its reset value. `LOADN` is active low, so a synchronizer that resets to `'0'` *loads the preset* on every reset. The system testbench caught exactly that (the display started at 00.42). Reset values must be the inactive level of the signal.
</details>

<details>
<summary><b>Q:</b> "Asynchronous assert, synchronous release": what does the reset process in <code>main_chronometer</code> buy you?</summary>

**A:** Reset takes effect immediately, even with no clock. But it's released on a clock edge, two flops later, so all registers leave reset in the same cycle. An asynchronous release close to an edge can violate recovery/removal time and let some flops start a cycle before others.
</details>

<details>
<summary><b>Q:</b> Spot the bug: <code>elsif rising_edge(MEM) then if MEM = '0' and ON_OFF = '1' then …</code></summary>

**A:** On a rising edge MEM has just become `'1'`, so the inner condition is never true: no lap is ever stored. Using a button as a clock is a second bug (no debouncing, a new clock domain). The fix: debounce MEM into a one-cycle pulse and use it as an enable on `H` (`memory.vhd`).
</details>

<details>
<summary><b>Q:</b> What makes a testbench "self-checking"?</summary>

**A:** It computes the expected result itself and uses `assert`/`report … severity error`, then ends with a PASS/FAIL report that a script can test, instead of waiting for a human to read a waveform. `counter_tb` runs a reference model next to the DUT; `afficheur_7_tb` writes the segments as letters ("abcdef") so it doesn't copy the table it checks.
</details>

<details>
<summary><b>Q:</b> Why does the system testbench run the chronometer with <code>FCLK =&gt; 1_000_000</code>?</summary>

**A:** One simulated second at 50 MHz is 50 million cycles. A generic lets the same RTL run with a 1 MHz clock in simulation (1 s = 1 million cycles) and 50 MHz on the board. The tick logic is identical; only `TICK1US_DIV` changes, and `FDIV_tb` tests both values.
</details>

<details>
<summary><b>Q:</b> What goes in an XDC (Vivado) or SDC/QSF (Quartus) file, and what happens without a clock constraint?</summary>

**A:** Pin locations and I/O standards (QSF in Quartus, XDC in Vivado) and timing: `create_clock -period 20 [get_ports H]`, false paths on asynchronous inputs. Without `create_clock` the timing analyser has no target, so the tool may report "unconstrained" and never tell you a path is too slow.
</details>

<details>
<summary><b>Q (FPGA interview):</b> Design a clock divider that produces a 1 Hz LED blink from 50 MHz. What do you answer?</summary>

**A:** 1 Hz blink = 0.5 s on, 0.5 s off. A counter 0..24,999,999 on `H` pulses an enable at the top; a register on `H`, enabled by that pulse, toggles and drives the LED. Then say you would not feed that toggled signal to any other flop's clock pin. That last sentence is what the interviewer listens for.
</details>

<details>
<summary><b>Q (FPGA interview):</b> A signal crosses from a 100 MHz domain to a 25 MHz domain. Is a 2-flop synchronizer enough?</summary>

**A:** For a slow single-bit *level*, yes. For a one-cycle pulse, no: the slow domain can miss it entirely; stretch it or use a toggle + edge detect. For a multi-bit bus, no: bits can be caught on different cycles; use Gray code, a handshake, or an asynchronous FIFO. This design avoids the question by having one clock.
</details>

<details>
<summary><b>Q:</b> In the waveform in the README, <code>CARRY</code> shows a zero-width spike near 1420 ns. Real hardware glitch?</summary>

**A:** It's a delta-cycle glitch: the testbench changes `CET` and `LOADN` at the same instant, and the combinational `CARRY` briefly sees one before the other. In hardware, similar glitches exist on combinational outputs; they don't matter here because only flip-flops on the next `H` edge read `CARRY`. They would matter if `CARRY` drove a clock or left the chip.
</details>

## Try it yourself

1. **Blank leading zeros.** Show ` 3.21` instead of `03.21`.
   <details><summary>Hint</summary>Drive `DISP_4` with `"1111111"` when `MEM4 = "0000"`. Do it in the top level, not in `afficheur_7`, so the decoder stays reusable.</details>
2. **Count to 59.99, then minutes.** Make the tens-of-seconds digit wrap at 5.
   <details><summary>Hint</summary>Add a generic `MODULO : positive := 10` to `counter`, use `MODULO - 1` where it says 9, and pass 6 to `COUNT4`. Extend `counter_tb` with a second instance.</details>
3. **Dim the displays with PWM.** Add a brightness input.
   <details><summary>Hint</summary>A free-running 8-bit counter enabled by `TICK10US` gives a ~390 Hz period. Blank the segments when `counter >= brightness`. Never gate the clock.</details>
4. **Multiplex the displays.** Real boards often share one segment bus between digits.
   <details><summary>Hint</summary>Use `TICK1MS` to rotate a 2-bit digit select, mux the right `MEMx` into one `afficheur_7`, and drive one-hot digit-enable outputs.</details>
5. **Prove the debouncer in hardware terms.** What is the shortest press `debounce` accepts with `STABLE_TICKS = 20`?
   <details><summary>Hint</summary>`TICK1MS` is free-running, so the window is 19–20 ms (see the comment in `debounce.vhd` and the 4–6 µs check in `debounce_tb`).</details>

## Go deeper

- Pong P. Chu, *FPGA Prototyping by VHDL Examples* (Wiley, 2008): counters, debouncing, LED multiplexing, written for exactly this kind of board.
- David Harris and Sarah Harris, *Digital Design and Computer Architecture*, chapter 3 (sequential logic, synchronizers and metastability).
- Clifford E. Cummings, Don Mills, *Synchronous Resets? Asynchronous Resets? I am so confused! How will I ever know which to use?* (SNUG 2002), and its follow-up *Asynchronous & Synchronous Reset Design Techniques – Part Deux* (SNUG 2003).
- Clifford E. Cummings, *Clock Domain Crossing (CDC) Design & Verification Techniques Using SystemVerilog* (SNUG 2008): the ideas apply to VHDL unchanged.
- Jack Ganssle, *A Guide to Debouncing*: measurements of real switch bounce.
- GHDL documentation: https://ghdl.github.io/ghdl/
