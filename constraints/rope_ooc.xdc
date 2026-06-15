# Out-of-context timing constraints for the hand-RTL RoPE kernel (rope_engine_axis).
# Single synchronous clock domain. Period is overridden by the impl script via
# the ROPE_PERIOD_NS environment value; the default here is the 400 MHz floor.
create_clock -name clk -period 2.500 [get_ports clk]

# Asynchronous active-low reset: synchronous-deassert design, false-path the pin.
set_false_path -from [get_ports rst_n]
