# Synchronous and Asynchronous FIFO

8-entry × 8-bit synchronous and asynchronous FIFOs in Verilog. The synchronous FIFO buffers data within a single clock domain using read and write pointers with registered full and empty flags. The asynchronous FIFO moves data safely between two unrelated clocks using Gray-coded pointers and 2-flop synchronizers. Both designs are verified in simulation and synthesized and implemented for a Xilinx Artix-7 FPGA in Vivado.

## Design

| | Synchronous FIFO | Asynchronous FIFO |
|---|---|---|
| Depth × width | 8 × 8-bit | 8 × 8-bit |
| Clocks | 1 (`clk`) | 2 independent (`wclk`, `rclk`) |
| Pointers | 3-bit binary | 4-bit (extra wrap bit), binary + Gray |
| Full / empty | Registered, from next-state pointers | Full in write domain, empty in read domain |
| Read data | Registered | Registered |

**Asynchronous FIFO: clock domain crossing**
- Each pointer is converted to Gray code before crossing, so only one bit changes per increment.
- The write pointer is synchronized into `rclk` and the read pointer into `wclk` through 2-flop synchronizers (`ASYNC_REG`).
- **Empty:** next read pointer equals the synchronized write pointer.
- **Full:** next write pointer equals the synchronized read pointer with its top two bits inverted.

## Verification (Vivado Simulation)

Testbenches cover write-to-full, read-to-empty, and simultaneous read/write, with the asynchronous FIFO run on mismatched write and read clocks.

## Implementation Results (Vivado, Artix-7)

| | Synchronous FIFO | Asynchronous FIFO |
|---|---|---|
| Target clock(s) | 100 MHz | 100 MHz write, 66.7 MHz read |
| Worst setup slack | +6.837 ns | +7.338 ns |
| Worst hold slack | +0.096 ns | +0.073 ns |
| Failing endpoints | 0 | 0 |
| LUTs (of which memory) | 15 (6) | 22 (6) |
| Flip-flops | 16 | 40 |
| Clock crossings (CDC) | – | 16 / 16 safe |

Timing is for internal register-to-register paths; I/O timing depends on the board and is not constrained. Clock crossings are bounded with `set_max_delay -datapath_only`.

## Repository Structure

```
├── rtl/
│   ├── syncFIFO.v
│   └── async_fifo.v
├── tb/
│   ├── tb_syncFIFO.v
│   └── tb_async_fifo.v
├── constraints/
│   ├── syncFIFO.xdc
│   └── async_fifo.xdc
└── images/           # Vivado report screenshots
```
