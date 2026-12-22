#################################################################################
#
# Created by Genus(TM) Synthesis Solution 20.11-s111_1 on Tue Dec 22 12:14:40 IST 2026
#
#################################################################################

## library_sets
create_library_set -name LS_SS_M40 \
    -timing { /home/user1/1TOPS/Darshan/std_cell_lib/tcbn28hpcplusbwp30p140hvtssg0p72vm40c_ccs.lib \
              /home/user1/1TOPS/Darshan/sram_lib/ts1n28hpcphvtb8192x32m4swbaso_180a_ssg0p81vm40c.lib \
              /home/user1/1TOPS/Darshan/rom/ts3n28hpcpa1024x32m8fbs_130a_ssg0p81vm40c.lib \
              /home/install/pdk/Standard_IO/tphn28hpcpgv18_170d/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18ssg0p81v1p62vm40c.lib }
create_library_set -name LS_SS_125 \
    -timing { /home/user1/1TOPS/Darshan/std_cell_lib/tcbn28hpcplusbwp30p140hvtssg0p72v125c_ccs.lib \
              /home/user1/1TOPS/Darshan/sram_lib/ts1n28hpcphvtb8192x32m4swbaso_180a_ssg0p81v125c.lib \
              /home/user1/1TOPS/Darshan/rom/ts3n28hpcpa1024x32m8fbs_130a_ssg0p81v125c.lib \
              /home/install/pdk/Standard_IO/tphn28hpcpgv18_170d/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18ssg0p81v1p62v125c.lib }

## timing_condition
create_timing_condition -name TC_SS_M40 \
    -library_sets { LS_SS_M40 }
create_timing_condition -name TC_SS_125 \
    -library_sets { LS_SS_125 }

## rc_corner
create_rc_corner -name default_emulate_rc_corner \
    -temperature -40.0 \
    -pre_route_res 1.0 \
    -pre_route_cap 1.0 \
    -pre_route_clock_res 0.0 \
    -pre_route_clock_cap 0.0 \
    -post_route_res {1.0 1.0 1.0} \
    -post_route_cap {1.0 1.0 1.0} \
    -post_route_cross_cap {1.0 1.0 1.0} \
    -post_route_clock_res {1.0 1.0 1.0} \
    -post_route_clock_cap {1.0 1.0 1.0}

## delay_corner
create_delay_corner -name DC_SS_M40 \
    -early_timing_condition { TC_SS_M40 } \
    -late_timing_condition { TC_SS_M40 } \
    -early_rc_corner default_emulate_rc_corner \
    -late_rc_corner default_emulate_rc_corner
create_delay_corner -name DC_SS_125 \
    -early_timing_condition { TC_SS_125 } \
    -late_timing_condition { TC_SS_125 } \
    -early_rc_corner default_emulate_rc_corner \
    -late_rc_corner default_emulate_rc_corner

## constraint_mode
create_constraint_mode -name FUNC \
    -sdc_files { /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.FUNC.sdc }

## analysis_view
create_analysis_view -name AV_SS_M40 \
    -constraint_mode FUNC \
    -delay_corner DC_SS_M40
create_analysis_view -name AV_SS_125 \
    -constraint_mode FUNC \
    -delay_corner DC_SS_125

## set_analysis_view
set_analysis_view -setup { AV_SS_M40 AV_SS_125 } \
                  -hold { AV_SS_M40 AV_SS_125 }
