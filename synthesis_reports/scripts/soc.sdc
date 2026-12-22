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

set SPI_CLK_PERIOD  80.0;       ;# 12.5 MHz
set VIR_SPI_CLK     vir_spi_clk_i;


############################
# 3. CLOCK UNCERTAINTY
############################
#
# Initial C2S FIFO budget:
# Clock uncertainty = 2.5% of clock period
#
# For 2 ns:
# Setup uncertainty = 0.05 ns
# Hold uncertainty = 0.05 ns
# NOTE:
# Initial assumption; final value should be derived from
# clock jitter, skew, variation and project methodology.
############################

set CLK_SKEW_setup  [expr $CLK_PERIOD * 0.025];
set CLK_SKEW_hold   [expr $CLK_PERIOD * 0.025];

############################
# 4. CLOCK TRANSITION
############################
# Maximum transition = 10% of clock period
# Minimum transition = 5% of clock period
#
# For 2 ns:
# Minimum = 0.1 ns
# Maximum = 0.2 ns
############################

set CLK_MINRISE     [expr $CLK_PERIOD * 0.05];
set CLK_MAXRISE     [expr $CLK_PERIOD * 0.10];
set CLK_MINFALL     [expr $CLK_PERIOD * 0.05];
set CLK_MAXFALL     [expr $CLK_PERIOD * 0.10];

############################
# 5. EXTERNAL INPUT TRANSITION
############################
#
# Initial assumed input transition:
# Minimum = 0.2 ns
# Maximum = 0.6 ns
############################
set MIN_PORT        [expr $CLK_PERIOD * 0.10];
set MAX_PORT        [expr $CLK_PERIOD * 0.30];

############################
# 6. INPUT DELAY BUDGET
#############################
# Minimum input delay = 15% of 2 ns = 0.30 ns
# Maximum input delay = 51.67% of 2 ns = 1.0334 ns
############################

set IN_DELAY_MAX    [expr $CLK_PERIOD * 0.51670];
set IN_DELAY_MIN    [expr $CLK_PERIOD * 0.15];

############################
# 7. OUTPUT DELAY BUDGET
############################
#
# Initial C2S FIFO ratios:
# Minimum output delay = 8.76% of 2 ns ≈ 0.1752 ns
# Maximum output delay = 13.10% of 2 ns ≈ 0.262 ns
############################

set OUT_DELAY_MAX   [expr $CLK_PERIOD * 0.131];
set OUT_DELAY_MIN   [expr $CLK_PERIOD * 0.0876];

############################
# 8. SPI I/O DELAY BUDGET (12.5 MHz -> 80.0 ns period)
############################
# Conservative starting budgets (~37.5% external / ~62.5% internal)
# covering typical SPI Flash datasheet timing + PCB trace delay:
#   SPI_IN_MAX  = 30.0 ns (37.5% of 80 ns) -> External Flash clk-to-Q + max PCB delay (leaves 50 ns internal setup)
#   SPI_IN_MIN  =  5.0 ns ( 6.25% of 80 ns) -> External Flash min output hold + min PCB delay (hold check)
#   SPI_OUT_MAX = 30.0 ns (37.5% of 80 ns) -> External Flash setup time + max PCB delay (leaves 50 ns internal launch)
#   SPI_OUT_MIN =  2.0 ns ( 2.5% of 80 ns) -> Conservative min output delay for external Flash hold margin
############################

set SPI_IN_MAX      30.0;
set SPI_IN_MIN      5.0;
set SPI_OUT_MAX     30.0;
set SPI_OUT_MIN     2.0;

##########################
# 9. CLOCK CONSTRAINTS 
##########################

create_clock -name "$CLK_NAME" \
    -period "$CLK_PERIOD" \
    -waveform "0 [expr $CLK_PERIOD / 2.0]" \
    [get_ports "PAD_clk"]

############################
# 10. VIRTUAL CLOCK
############################
# STA-only clock representing the external timing reference.
# No physical port is associated with this clock.
#
# Input/output delays are referenced to this clock.
############################

create_clock -name "$VIR_CLK_NAME" -period "$CLK_PERIOD"
create_clock -name "$VIR_SPI_CLK"  -period "$SPI_CLK_PERIOD"


############################
# 11. CLOCK SOURCE LATENCY
############################
# Primary 500 MHz (2.0 ns) clock pre-CTS source latency (fixed min/max bounds)
set_clock_latency -source -max 0.50 [get_clocks clk]
set_clock_latency -source -min 0.20 [get_clocks clk]

# Virtual system clock (match clk latency unless board/PHY skew is modeled)
set_clock_latency -source -max 0.50 [get_clocks vir_clk_i]
set_clock_latency -source -min 0.20 [get_clocks vir_clk_i]

# Virtual SPI clock (12.5 MHz / 80.0 ns; keep small or matched if synchronous to SPI)
set_clock_latency -source -max 0.50 [get_clocks vir_spi_clk_i]
set_clock_latency -source -min 0.20 [get_clocks vir_spi_clk_i]

# Corner-specific OCV / derate (preferred over -early/-late on set_clock_latency)
# Apply inside the respective view/mode SDC or MMMC setup:
# set_timing_derate -early 0.90 [all_clocks]
# set_timing_derate -late  1.10 [all_clocks]


######################
# 12. Clock Transition
######################
set_clock_transition -rise -min $CLK_MINRISE [get_clocks $CLK_NAME]
set_clock_transition -rise -max $CLK_MAXRISE [get_clocks $CLK_NAME]
set_clock_transition -fall -min $CLK_MINFALL [get_clocks $CLK_NAME]
set_clock_transition -fall -max $CLK_MAXFALL [get_clocks $CLK_NAME]

#######################
# 13. Clock Uncertainty
#######################
set_clock_uncertainty -setup $CLK_SKEW_setup [get_clocks $CLK_NAME]
set_clock_uncertainty -hold  $CLK_SKEW_hold  [get_clocks $CLK_NAME]

###############################################
# 14. INPUT TRANSITION (All Input & Bidir Pads) 
###############################################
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

#####################################
 #15. INPUT PORT DELAY
#####################################
# GPIO (500 MHz)
set_input_delay -add_delay -clock $VIR_CLK_NAME -max $IN_DELAY_MAX [get_ports {PAD_gpio[*]}]
set_input_delay -add_delay -clock $VIR_CLK_NAME -min $IN_DELAY_MIN [get_ports {PAD_gpio[*]}]

# SPI (12.5 MHz)
set_input_delay -add_delay -clock $VIR_SPI_CLK -max $SPI_IN_MAX [get_ports {PAD_spi_io[*]}]
set_input_delay -add_delay -clock $VIR_SPI_CLK -min $SPI_IN_MIN [get_ports {PAD_spi_io[*]}]

#####################################
# 16. OUTPUT PORT DELAY
##################################### 
# GPIO (500 MHz)
set_output_delay -add_delay -clock $VIR_CLK_NAME -max $OUT_DELAY_MAX [get_ports {PAD_gpio[*]}]
set_output_delay -add_delay -clock $VIR_CLK_NAME -min $OUT_DELAY_MIN [get_ports {PAD_gpio[*]}]

# SPI (12.5 MHz)
set_output_delay -add_delay -clock $VIR_SPI_CLK -max $SPI_OUT_MAX [get_ports PAD_spi_sck]
set_output_delay -add_delay -clock $VIR_SPI_CLK -min $SPI_OUT_MIN [get_ports PAD_spi_sck]

set_output_delay -add_delay -clock $VIR_SPI_CLK -max $SPI_OUT_MAX [get_ports PAD_spi_cs]
set_output_delay -add_delay -clock $VIR_SPI_CLK -min $SPI_OUT_MIN [get_ports PAD_spi_cs]

set_output_delay -add_delay -clock $VIR_SPI_CLK -max $SPI_OUT_MAX [get_ports {PAD_spi_io[*]}]
set_output_delay -add_delay -clock $VIR_SPI_CLK -min $SPI_OUT_MIN [get_ports {PAD_spi_io[*]}]


#####################################
# 17. LOAD SPECIFICATIONS (All Output & Bidir Pads) 
#####################################
set_load 5.0 [get_ports {PAD_gpio[*]}]
set_load 5.0 [get_ports PAD_spi_sck]
set_load 5.0 [get_ports PAD_spi_cs]
set_load 5.0 [get_ports {PAD_spi_io[*]}]
set_load 5.0 [get_ports PAD_uart_tx]
set_load 5.0 [get_ports PAD_i2c_sda]
set_load 5.0 [get_ports PAD_i2c_scl]


#####################################
# 18. MULTICYCLE PATHS (SPI 12.5 MHz <-> Core 500 MHz)
##################################### 
# Ratio = 80 ns / 2 ns = 40 cycles
set_multicycle_path -setup 40 -from [get_clocks $VIR_SPI_CLK] -to [get_clocks $CLK_NAME]
set_multicycle_path -hold  39 -from [get_clocks $VIR_SPI_CLK] -to [get_clocks $CLK_NAME]

set_multicycle_path -setup 40 -from [get_clocks $CLK_NAME] -to [get_clocks $VIR_SPI_CLK]
set_multicycle_path -hold  39 -from [get_clocks $CLK_NAME] -to [get_clocks $VIR_SPI_CLK]


#####################################
# 19. FALSE PATHS (Async Reset, UART, I2C)
##################################### 
set_false_path -from [get_ports PAD_rst_n] -to [all_registers]

set_false_path -from [get_ports PAD_uart_rx]
set_false_path -to   [get_ports PAD_uart_tx]

set_false_path -from [get_ports PAD_i2c_sda]
set_false_path -to   [get_ports PAD_i2c_sda]
set_false_path -from [get_ports PAD_i2c_scl]
set_false_path -to   [get_ports PAD_i2c_scl]

# Bounded max delay for GPIO outputs (gives P&R margin above pad + output_delay)
set_max_delay 3.5 -to [get_ports {PAD_gpio[*]}]


#####################################
# 20. GROUP PATHS
##################################### 
group_path -name I2R -from [all_inputs]    -to [all_registers]
group_path -name R2O -from [all_registers] -to [all_outputs]
group_path -name R2R -from [all_registers] -to [all_registers]
group_path -name I2O -from [all_inputs]    -to [all_outputs]
