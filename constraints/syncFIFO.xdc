## syncFIFO.xdc : constraints for syncFIFO (single clock domain)
## Add in Vivado: Add Sources -> Add or create constraints. Top module = syncFIFO.

## Clock: 10 ns = 100 MHz target. Change to match your testbench.
create_clock -period 10.000 -name clk [get_ports clk]

## No I/O delays on purpose: this is a block-level run, so timing covers the paths
## inside the FIFO (register to register). Pin timing depends on the board around it.

## No board / no pin numbers: let the flow run without pin locations.
## (Only needed for exploration. A bitstream would need real pins.)
set_property SEVERITY {Warning} [get_drc_checks NSTD-1]
set_property SEVERITY {Warning} [get_drc_checks UCIO-1]
