# ============================================================================
# basys3.xdc - pin constraints for the Basys 3 board (milestone 1: UART loopback)
#
# Pin numbers come from the Basys 3 board reference. Verify them against the
# official Basys 3 master XDC before the first hardware run.
# ============================================================================

# 100 MHz system clock on the board (period 10 ns)
set_property -dict { PACKAGE_PIN W5 IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]

# Center button (BTNC): used as the active-high reset (rst)
set_property -dict { PACKAGE_PIN U18 IOSTANDARD LVCMOS33 } [get_ports rst]

# USB-UART bridge (FT2232HQ). Names are from the FPGA's point of view:
#   rx = data coming IN from the PC  (FPGA input,  pin B18)
#   tx = data going OUT to the PC    (FPGA output, pin A18)
set_property -dict { PACKAGE_PIN B18 IOSTANDARD LVCMOS33 } [get_ports rx]
set_property -dict { PACKAGE_PIN A18 IOSTANDARD LVCMOS33 } [get_ports tx]
