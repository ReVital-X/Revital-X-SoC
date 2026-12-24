set_clock_latency -source -max 0.5 [get_clocks clk]
set_clock_latency -source -min 0.2 [get_clocks clk]
set_clock_latency -source -max 0.5 [get_clocks vir_clk_i]
set_clock_latency -source -min 0.2 [get_clocks vir_clk_i]
