###############################################################################
# synth_chip.tcl  -  Genus synthesis: chip top = IO pads (iopads.v) + core
#
# Run:  genus -f scripts/synth_chip.tcl -log logs/synth
#
# Reports written to $REPORT_DIR (each stage: generic / map / opt / final):
#   qor_<stage>.rpt, area_<stage>.rpt, gates_<stage>.rpt, timing_<stage>.rpt,
#   power_<stage>.rpt, sequential_<stage>.rpt, summary_<stage>.rpt
#   + check_design, check_timing_intent, clocks, design_rules, hierarchy,
#     area_hier, power_hier, messages, report_summary files
# Netlist / SDC / Innovus handoff files go to $OUTPUT_DIR
#
# Every report is wrapped in catch (see proc rpt), so one unsupported option
# prints a WARN line and the script keeps going. Check the log for "WARN(rpt)".
###############################################################################

#------------------------------ USER SETTINGS ---------------------------------
set BASE_DIR    "/home/user1/1TOPS/kowsalya/synthesis/run2/"
set DESIGN_TOP  "iopads"
set RTL_DIR     "$BASE_DIR/src"
set SDC_FILE    "$BASE_DIR/constraints/soc_1.sdc"
set OUTPUT_DIR  "$BASE_DIR/outputs"
set REPORT_DIR  "$BASE_DIR/reports"
set LOG_DIR     "$BASE_DIR/logs"

# RTL list (paths relative to $RTL_DIR, strictly in package/dependency order)
set RTL_FILES [list \
    bus/axi_lite/axi_pkg.sv \
    bus/axi_lite/axi_intf.sv \
    bus/common_cells/cc_pkg.sv \
    bus/common_cells/cc_lzc.sv \
    bus/common_cells/cc_fifo.sv \
    bus/common_cells/cc_onehot_to_bin.sv \
    bus/common_cells/cc_addr_decode_dync.sv \
    bus/common_cells/cc_addr_decode.sv \
    bus/common_cells/cc_fall_through_register.sv \
    bus/common_cells/cc_rr_arb_tree.sv \
    bus/common_cells/cc_spill_register_flushable.sv \
    bus/common_cells/cc_spill_register.sv \
    bus/axi_lite/axi_lite_to_apb.sv \
    bus/axi_lite/peripherals_pkg.sv \
    SoC/addr_map_pkg.sv \
    peripherals/gpio/apb_gpio.sv \
    peripherals/timer/timer.sv \
    peripherals/timer/apb_timer.sv \
    peripherals/i2c/i2c_master_bit_ctrl.sv \
    peripherals/i2c/i2c_master_byte_ctrl.sv \
    peripherals/i2c/apb_i2c.sv \
    peripherals/spi/spi_master_clkgen.sv \
    peripherals/spi/spi_master_rx.sv \
    peripherals/spi/spi_master_tx.sv \
    peripherals/spi/spi_master_fifo.sv \
    peripherals/spi/spi_master_apb_if.sv \
    peripherals/spi/spi_master_controller.sv \
    peripherals/spi/apb_spi_master.sv \
    peripherals/interrupt/apb_interrupt.sv \
    peripherals/uart/io_generic_fifo.sv \
    peripherals/uart/uart_interrupt.sv \
    peripherals/uart/uart_rx.sv \
    peripherals/uart/uart_tx.sv \
    peripherals/uart/apb_uart_sv.sv \
    core/rtl/data_ram.sv \
    core/rtl/instr_ram.sv \
    core/rtl/register_file.sv \
    core/rtl/csr_register_file.sv \
    core/rtl/csr_unit.sv \
    core/rtl/interrupt_controller.sv \
    core/rtl/alu.sv \
    core/rtl/alu_in1_mux.sv \
    core/rtl/alu_in2_mux.sv \
    core/rtl/alu_mul_csr_mux.sv \
    core/rtl/memtoreg_mux.sv \
    core/rtl/pc_mux.sv \
    core/rtl/immediate_generator.sv \
    core/rtl/stall_controller.sv \
    core/rtl/LSU_RVX.sv \
    core/rtl/Control_Unit.sv \
    core/rtl/Pipelined_M.sv \
    core/rtl/Stage2.sv \
    core/rtl/Stage1.sv \
    core/rtl/Memory_Ctrl.sv \
    core/rtl/CoreRV.sv \
    bridge/core2axi_lite.sv \
    bridge/corerv_axi_lite_top.sv \
    SoC/soc_top_axi_lite_apb.sv \
    SoC/iopads.sv
]

set USE_FF 0          ;# Set to 1 if you also want a min/hold SDF for GLS

file mkdir $OUTPUT_DIR
file mkdir $REPORT_DIR
file mkdir $LOG_DIR

#------------------------------ SEARCH PATH -----------------------------------
# Include BOTH $RTL_DIR and $RTL_DIR/bus/axi_lite so `include "*.svh" resolves
set_db / .init_hdl_search_path [list $RTL_DIR "$RTL_DIR/bus/axi_lite"]
catch {set_db / .hdl_error_on_blackbox true}

#------------------------------ LIBRARIES -------------------------------------
# ===== KEEP YOUR OWN LINES FROM THE OLD SCRIPT FOR THESE (I could only see part of it) =====
# set LIB_SS_125 / LIB_SS_M40 / LIB_FF_125 / LIB_FF_M40          (std cell)
# set SRAM_LIB_SS_125 / SRAM_LIB_SS_M40 / SRAM_LIB_FF_125 / SRAM_LIB_FF_M40
# set ROM_LIB_SS_125  / ROM_LIB_SS_M40  / ROM_LIB_FF_125  / ROM_LIB_FF_M40
# ===========================================================================================

###############################################################
# STANDARD CELL LIBRARY - SS
###############################################################
set LIB_SS_125 "/home/user1/1TOPS/Darshan/std_cell_lib/tcbn28hpcplusbwp30p140hvtssg0p72v125c_ccs.lib";
set LIB_SS_M40 "/home/user1/1TOPS/Darshan/std_cell_lib/tcbn28hpcplusbwp30p140hvtssg0p72vm40c_ccs.lib";

###############################################################
# STANDARD CELL LIBRARY - FF
###############################################################
set LIB_FF_125 "/home/user1/1TOPS/Darshan/std_cell_lib/tcbn28hpcplusbwp30p140hvtffg1p05v125c_ccs.lib";
set LIB_FF_M40 "/home/user1/1TOPS/Darshan/std_cell_lib/tcbn28hpcplusbwp30p140hvtffg1p05vm40c_ccs.lib";

###############################################################
# SRAM LIBRARY - SS
###############################################################
set SRAM_LIB_SS_125 "/home/user1/1TOPS/Darshan/sram_lib/ts1n28hpcphvtb8192x32m4swbaso_180a_ssg0p81v125c.lib";
set SRAM_LIB_SS_M40 "/home/user1/1TOPS/Darshan/sram_lib/ts1n28hpcphvtb8192x32m4swbaso_180a_ssg0p81vm40c.lib";

###############################################################
# SRAM LIBRARY - FF
###############################################################
set SRAM_LIB_FF_125 "/home/user1/1TOPS/Darshan/sram_lib/ts1n28hpcphvtb8192x32m4swbaso_180a_ffg1p05v125c.lib";
set SRAM_LIB_FF_M40 "/home/user1/1TOPS/Darshan/sram_lib/ts1n28hpcphvtb8192x32m4swbaso_180a_ffg1p05vm40c.lib";

###############################################################
# ROM LIBRARY - FF
###############################################################
set ROM_LIB_FF_125 "/home/user1/1TOPS/Darshan/rom/ts3n28hpcpa1024x32m8fbs_130a_ffg1p05v125c.lib";
set ROM_LIB_FF_M40 "/home/user1/1TOPS/Darshan/rom/ts3n28hpcpa1024x32m8fbs_130a_ffg1p05vm40c.lib";

###############################################################
# ROM LIBRARY - SS
###############################################################
set ROM_LIB_SS_125 "/home/user1/1TOPS/Darshan/rom/ts3n28hpcpa1024x32m8fbs_130a_ssg0p81v125c.lib";
set ROM_LIB_SS_M40 "/home/user1/1TOPS/Darshan/rom/ts3n28hpcpa1024x32m8fbs_130a_ssg0p81vm40c.lib";

###############################################################
# IO LIB - SS
###############################################################
set IO_LIB_SS_M40 "/home/install/pdk/Standard_IO/tphn28hpcpgv18_170d/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18ssg0p81v1p62vm40c.lib";
set IO_LIB_SS_125 "/home/install/pdk/Standard_IO/tphn28hpcpgv18_170d/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18ssg0p81v1p62v125c.lib";

###############################################################
# IO LIB - FF
###############################################################
set IO_LIB_FF_M40 "/home/install/pdk/Standard_IO/tphn28hpcpgv18_170d/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18ffg0p99v1p98vm40c.lib";
set IO_LIB_FF_125 "/home/install/pdk/Standard_IO/tphn28hpcpgv18_170d/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18ffg0p99v1p98v125c.lib";


#read_libs [list \
#    $LIB_SS_M40 \
#    $LIB_SS_125 \
#    $SRAM_LIB_SS_M40 \
#    $SRAM_LIB_SS_125 \
#    $ROM_LIB_SS_M40 \
#    $ROM_LIB_SS_125 \
#    $IO_LIB_SS_M40 \
#    $IO_LIB_SS_125 \
#    $IO_LIB_FF_M40 \
#    $IO_LIB_FF_125 \
    
#];
#------------------------------ MMMC: LIBRARY SETS ----------------------------
# SS -40C
create_library_set -name LS_SS_M40 -timing [list \
    $LIB_SS_M40 $SRAM_LIB_SS_M40 $ROM_LIB_SS_M40 $IO_LIB_SS_M40 ]

# SS 125C
create_library_set -name LS_SS_125 -timing [list \
    $LIB_SS_125 $SRAM_LIB_SS_125 $ROM_LIB_SS_125 $IO_LIB_SS_125 ]

if {$USE_FF} {
    # FF -40C
    create_library_set -name LS_FF_M40 -timing [list \
        $LIB_FF_M40 $SRAM_LIB_FF_M40 $ROM_LIB_FF_M40 $IO_LIB_FF_M40 ]
    # FF 125C
    create_library_set -name LS_FF_125 -timing [list \
        $LIB_FF_125 $SRAM_LIB_FF_125 $ROM_LIB_FF_125 $IO_LIB_FF_125 ]
}

create_timing_condition -name TC_SS_M40 \
    -library_sets [list LS_SS_M40];

create_timing_condition -name TC_SS_125 \
    -library_sets [list LS_SS_125]; 


create_delay_corner -name DC_SS_M40 \
    -timing_condition TC_SS_M40;

create_delay_corner -name DC_SS_125 \
    -timing_condition TC_SS_125;

create_constraint_mode -name FUNC -sdc_files [list $SDC_FILE]

create_analysis_view -name AV_SS_M40 -constraint_mode FUNC -delay_corner DC_SS_M40
create_analysis_view -name AV_SS_125 -constraint_mode FUNC -delay_corner DC_SS_125

if {$USE_FF} {
    create_delay_corner -name DC_FF_M40 -library_set LS_FF_M40
    create_delay_corner -name DC_FF_125 -library_set LS_FF_125
    create_analysis_view -name AV_FF_M40 -constraint_mode FUNC -delay_corner DC_FF_M40
    create_analysis_view -name AV_FF_125 -constraint_mode FUNC -delay_corner DC_FF_125
    set_analysis_view -setup {AV_SS_M40 AV_SS_125} -hold {AV_FF_M40 AV_FF_125}
} else {
    set_analysis_view -setup {AV_SS_M40 AV_SS_125}
}

#------------------------------ HELPER PROCS ----------------------------------
# run a report command, redirect to $REPORT_DIR/<name>.rpt, never abort
proc rpt {name cmd} {
    global REPORT_DIR
    if {[catch {eval "$cmd > $REPORT_DIR/${name}.rpt"} err]} {
        puts "WARN(rpt): $name not generated -> $err"
    }
}

# instance / flop counts per stage
proc write_summary {tag} {
    global REPORT_DIR
    set f [open $REPORT_DIR/summary_${tag}.rpt w]
    puts $f "Stage                 : $tag"
    puts $f "Time                  : [clock format [clock seconds]]"
    catch {puts $f "Total instances       : [llength [get_db insts]]"}
    catch {puts $f "Sequential instances  : [llength [get_db insts -if {.is_sequential == true}]]"}
    catch {puts $f "Hierarchical instances: [llength [get_db hinsts]]"}
    close $f
}

proc stage_reports {tag} {
    rpt qor_${tag}        "report_qor"
    rpt area_${tag}       "report_area"
    rpt gates_${tag}      "report_gates"
    rpt timing_${tag}     "report_timing -max_paths 10"
    rpt power_${tag}      "report_power"
    rpt sequential_${tag} "report_sequential"
    write_summary $tag
}

#------------------------------ READ + ELABORATE ------------------------------
set t0 [clock seconds]
read_hdl -sv -define {SYNTHESIS COMMON_CELLS_ASSERTS_OFF} $RTL_FILES
elaborate $DESIGN_TOP
init_design
rpt check_design_unresolved "check_design -unresolved"
rpt check_design_all        "check_design -all"
rpt hierarchy_elab          "report_hierarchy"

# Pads are library hard cells: do not let synthesis touch or resize them.
# (attribute names can differ by Genus version - check man if this WARNs)
if {[catch {
    set pad_insts [get_db insts -if {.base_cell.name =~ P*DGZ* || .base_cell.name =~ P*POC*}]
    if {[llength $pad_insts] > 0} { set_db $pad_insts .dont_touch true }
} err]} {
    puts "WARN: could not set dont_touch on pad cells -> $err"
}

#------------------------------ SYNTHESIS SETTINGS ----------------------------
set_db / .syn_generic_effort high
set_db / .syn_map_effort     high
set_db / .syn_opt_effort     high
catch {set_db / .auto_ungroup none}      ;# keep iopads / core hierarchy for P&R

rpt clocks            "report_clocks"
rpt check_timing      "check_timing_intent -verbose"

#------------------------------ SYNTHESIS -------------------------------------


catch {set_db / .dp_analytical_opt extreme}   ;# Optimizes the 32-bit ALU comparator tree during syn_generic/syn_map
syn_generic
stage_reports generic

syn_map
stage_reports map

catch {set_db / .tns_opto true}
#catch {set_db / .iopt_force_sizing true}
#catch {path_adjust -delay -1500 -from [get_ports rst] -name pa_rst_opt}
syn_opt
syn_opt -incremental
#catch {delete_obj [get_db exceptions *pa_rst_opt*]}
rpt check_timing_final "check_timing_intent -verbose"
write_db $OUTPUT_DIR/${DESIGN_TOP}_final.db


syn_opt
stage_reports opt

#------------------------------ FINAL REPORTS ---------------------------------
stage_reports final
rpt timing_top50    "report_timing -max_paths 50"
rpt area_hier       "report_area -depth 2"
rpt power_hier      "report_power -by_hierarchy"
rpt design_rules    "report_design_rules"
rpt clock_gating    "report_clock_gating"
rpt hierarchy_final "report_hierarchy"
rpt messages        "report_messages"
#catch {report_summary -directory $REPORT_DIR}

#------------------------------ WRITE OUTPUTS ---------------------------------
write_hdl > $OUTPUT_DIR/${DESIGN_TOP}_syn.v
if {[catch {write_sdc -view AV_SS_125 > $OUTPUT_DIR/${DESIGN_TOP}_syn.sdc}]} {
    catch {write_sdc > $OUTPUT_DIR/${DESIGN_TOP}_syn.sdc}
}
catch {write_design -innovus -base_name $OUTPUT_DIR/${DESIGN_TOP}}
if {[catch {write_sdf -view AV_SS_125 -edges check_edge -setuphold split > $OUTPUT_DIR/${DESIGN_TOP}_syn.sdf}]} {
    catch {write_sdf > $OUTPUT_DIR/${DESIGN_TOP}_syn.sdf}
}

puts "Synthesis finished in [expr {[clock seconds] - $t0}] s. Reports: $REPORT_DIR"
###############################################################
# DONE
###############################################################

puts "==========================================================";
puts " CoreRV 500 MHz MCMM SYNTHESIS COMPLETED";
puts "==========================================================";
puts "Design : $DESIGN_TOP";
puts "Technology : TSMC 28nm";
puts "Target : 500 MHz";
puts "Clock Period: 2.0 ns";
puts "Corners : SS_M40 / SS_125";
puts "Reports : $REPORT_DIR";
puts "Outputs : $OUTPUT_DIR";
puts "==========================================================";


# exit
