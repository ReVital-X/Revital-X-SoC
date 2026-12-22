set_clock_latency -source -max -late 0.5 [get_clocks clk]
set_clock_latency -source -max -early 0.4 [get_clocks clk]
set_clock_latency -source -min -early 0.2 [get_clocks clk]
set_clock_latency -source -min -late 0.3 [get_clocks clk]
