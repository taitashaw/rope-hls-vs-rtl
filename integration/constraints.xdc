# Integrated design constraints: single 400 MHz clock on the external clk port.
# Both kernel chains run on this one clock; there are no other clocks and no
# asynchronous crossings.
create_clock -name clk -period 2.500 [get_ports clk]
set_false_path -from [get_ports resetn]
