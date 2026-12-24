############### SDC CONSTRAINTS ############
############################
# 1. UNITS
############################

set_units -time 1.0ns;
set_units -capacitance 1.0pF;


############################
# 2. BASIC CLOCK PARAMETERS
############################

set CLK_PERIOD      2.0;        ;# 500 MHz (change to 10.0 for 100 MHz)
set CLK_NAME        clk;
set VIR_CLK_NAME    vir_clk_i;
set VIR_SPI_CLK     vir_spi_clk_i;

set SPI_CLK_PERIOD  80.0;

############################
# 3. CLOCK UNCERTAINTY
############################
# Initial C2S FIFO budget:
# Clock uncertainty = 2.5% of clock period
# For 2 ns: Setup = 0.05 ns, Hold = 0.05 ns
############################

set CLK_SKEW_setup  [expr $CLK_PERIOD * 0.025];
set CLK_SKEW_hold   [expr $CLK_PERIOD * 0.025];


############################
# 4. CLOCK TRANSITION
############################
# Maximum transition = 10% of clock period (0.2 ns)
# Minimum transition =  5% of clock period (0.1 ns)
############################

set CLK_MINRISE     [expr $CLK_PERIOD * 0.05];
set CLK_MAXRISE     [expr $CLK_PERIOD * 0.10];
set CLK_MINFALL     [expr $CLK_PERIOD * 0.05];
set CLK_MAXFALL     [expr $CLK_PERIOD * 0.10];


############################
# 5. EXTERNAL INPUT TRANSITION
############################
# Minimum = 0.2 ns, Maximum = 0.6 ns
############################

set MIN_PORT        [expr $CLK_PERIOD * 0.10];
set MAX_PORT        [expr $CLK_PERIOD * 0.30];


############################
# 6. INPUT DELAY BUDGET
############################
# Minimum input delay = 15% of 2 ns    = 0.30 ns
# Maximum input delay = 51.67% of 2 ns = 1.0334 ns
############################

set IN_DELAY_MAX    [expr $CLK_PERIOD * 0.51670];
set IN_DELAY_MIN    [expr $CLK_PERIOD * 0.15];

############################
# 7. OUTPUT DELAY BUDGET
############################
# Minimum output delay =  8.76% of 2 ns = 0.1752 ns
# Maximum output delay = 13.10% of 2 ns = 0.2620 ns
############################

set OUT_DELAY_MAX   [expr $CLK_PERIOD * 0.131];
set OUT_DELAY_MIN   [expr $CLK_PERIOD * 0.0876];

############################
# 8. CLOCK CONSTRAINTS
############################

create_clock -name "clk" \
    -period "$CLK_PERIOD" \
    -waveform "0 [expr $CLK_PERIOD / 2.0]" \
    [get_ports "PAD_clk"]

# Generated SPI Clock (500 MHz / 40 = 12.5 MHz, outgoing clock domain)
create_generated_clock -name "vir_spi_clk_i" \
    -source [get_ports "PAD_clk"] \
    -divide_by 40 \
    [get_pins "u_core/i_spi/u_spictrl/u_clkgen/spi_clk_reg/q"]


############################
# 9. VIRTUAL CLOCK
############################
# STA-only clock representing the external timing reference.
# No physical port is associated with this clock.
# Input/output delays are referenced to this clock.
############################

create_clock -name "vir_clk_i" -period "$CLK_PERIOD"
#create_clock -name "vir_spi_out_clk" -period "$SPI_CLK_PERIOD"


############################
# 10. CLOCK SOURCE LATENCY
############################
# Primary 500 MHz (2.0 ns) clock pre-CTS source latency (fixed min/max bounds)
set_clock_latency -source -max 0.50 [get_clocks clk]
set_clock_latency -source -min 0.20 [get_clocks clk]

# Virtual system clock (matched to master clk)
set_clock_latency -source -max 0.50 [get_clocks vir_clk_i]
set_clock_latency -source -min 0.20 [get_clocks vir_clk_i]

# Uncomment if vir_spi_out_clk is created in Section 9:
# set_clock_latency -source -max 0.50 [get_clocks vir_spi_out_clk]
# set_clock_latency -source -min 0.20 [get_clocks vir_spi_out_clk]


############################
# 11. CLOCK TRANSITION
############################

set_clock_transition -rise -min $CLK_MINRISE [get_clocks clk]
set_clock_transition -rise -max $CLK_MAXRISE [get_clocks clk]
set_clock_transition -fall -min $CLK_MINFALL [get_clocks clk]
set_clock_transition -fall -max $CLK_MAXFALL [get_clocks clk]


############################
# 12. CLOCK UNCERTAINTY
############################

set_clock_uncertainty -setup $CLK_SKEW_setup [get_clocks clk]
set_clock_uncertainty -hold  $CLK_SKEW_hold  [get_clocks clk]


############################
# 13. INPUT TRANSITION (All Input & Bidir Pads)
############################

set_input_transition -max $MAX_PORT [get_ports PAD_rst_n]
set_input_transition -min $MIN_PORT [get_ports PAD_rst_n]

set_input_transition -max $MAX_PORT [get_ports {PAD_gpio[*]}]
set_input_transition -min $MIN_PORT [get_ports {PAD_gpio[*]}]

set_input_transition -max $MAX_PORT [get_ports {PAD_spi_io[*]}]
set_input_transition -min $MIN_PORT [get_ports {PAD_spi_io[*]}]

set_input_transition -max $MAX_PORT [get_ports PAD_uart_rx]
set_input_transition -min $MIN_PORT [get_ports PAD_uart_rx]

set_input_transition -max $MAX_PORT [get_ports PAD_i2c_sda]
set_input_transition -min $MIN_PORT [get_ports PAD_i2c_sda]

set_input_transition -max $MAX_PORT [get_ports PAD_i2c_scl]
set_input_transition -min $MIN_PORT [get_ports PAD_i2c_scl]


############################
# 14. INPUT PORT DELAY
############################

# GPIO (500 MHz)
set_input_delay -add_delay -clock vir_clk_i -max $IN_DELAY_MAX [get_ports {PAD_gpio[*]}]
set_input_delay -add_delay -clock vir_clk_i -min $IN_DELAY_MIN [get_ports {PAD_gpio[*]}]

# SPI data pads (launched externally by 12.5 MHz SPI slave)
set_input_delay -add_delay -clock vir_clk_i -max $IN_DELAY_MAX [get_ports {PAD_spi_io[*]}]
set_input_delay -add_delay -clock vir_clk_i -min $IN_DELAY_MIN [get_ports {PAD_spi_io[*]}]


############################
# 15. OUTPUT PORT DELAY
############################

# GPIO (500 MHz)
set_output_delay -add_delay -clock vir_clk_i -max $OUT_DELAY_MAX [get_ports {PAD_gpio[*]}]
set_output_delay -add_delay -clock vir_clk_i -min $OUT_DELAY_MIN [get_ports {PAD_gpio[*]}]

# SPI data/CS pads (synchronous reference; PAD_spi_sck omitted)

set_output_delay -add_delay -clock vir_clk_i -max $OUT_DELAY_MAX [get_ports PAD_spi_cs]
set_output_delay -add_delay -clock vir_clk_i -min $OUT_DELAY_MIN [get_ports PAD_spi_cs]

set_output_delay -add_delay -clock vir_clk_i -max $OUT_DELAY_MAX [get_ports {PAD_spi_io[*]}]
set_output_delay -add_delay -clock vir_clk_i -min $OUT_DELAY_MIN [get_ports {PAD_spi_io[*]}]


############################
# 16. LOAD SPECIFICATIONS (All Output & Bidir Pads)
############################

set_load 5.0 [get_ports {PAD_gpio[*]}]
set_load 5.0 [get_ports PAD_spi_sck]
set_load 5.0 [get_ports PAD_spi_cs]
set_load 5.0 [get_ports {PAD_spi_io[*]}]
set_load 5.0 [get_ports PAD_uart_tx]
set_load 5.0 [get_ports PAD_i2c_sda]
set_load 5.0 [get_ports PAD_i2c_scl]


############################
# 17. GROUP PATHS
############################

group_path -name I2R -from [all_inputs]    -to [all_registers]
group_path -name R2O -from [all_registers] -to [all_outputs]
group_path -name R2R -from [all_registers] -to [all_registers]
group_path -name I2O -from [all_inputs]    -to [all_outputs]

