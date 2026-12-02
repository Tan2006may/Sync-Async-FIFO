## async_fifo.xdc : constraints for async_fifo (two unrelated clocks)
## Add in Vivado: Add Sources -> Add or create constraints. Top module = async_fifo.

## Clocks: periods are TARGETS I picked (wclk 100 MHz, rclk 66.7 MHz).
## Change them to match the clocks in your testbench.
create_clock -period 10.000 -name wclk [get_ports wclk]
create_clock -period 15.000 -name rclk [get_ports rclk]

## Synchronizer flops (q1,q2 = read pointer into wclk; q3,q4 = write pointer into rclk).
## ASYNC_REG makes the tools keep each pair together and recognise them as synchronizers.
set_property ASYNC_REG TRUE [get_cells {q1_reg[*] q2_reg[*] q3_reg[*] q4_reg[*]}]

## Clock crossings (gray pointers, and memory -> rdata).
## Not a normal timing check: the clocks are unrelated, so we only bound the
## wire delay (data path only) to keep the gray-code bits close together.
## 10 ns = the faster clock's period.
## Do NOT add set_clock_groups -asynchronous as well: it would cancel these two lines.
set_max_delay -datapath_only -from [get_clocks wclk] -to [get_clocks rclk] 10.000
set_max_delay -datapath_only -from [get_clocks rclk] -to [get_clocks wclk] 10.000

## No I/O delays on purpose: this is a block-level run, so timing covers the paths
## inside the FIFO (register to register). Pin timing depends on the board around it.

## rst goes to both clock domains (no clock owns it), so it is not timed.
set_false_path -from [get_ports rst]

## No board / no pin numbers: let the flow run without pin locations.
set_property SEVERITY {Warning} [get_drc_checks NSTD-1]
set_property SEVERITY {Warning} [get_drc_checks UCIO-1]
