################################################################################
#
# Innovus setup file
# Created by Genus(TM) Synthesis Solution 20.11-s111_1
#   on 12/22/2026 12:14:41
#
################################################################################
#
# Genus(TM) Synthesis Solution setup file
# This file can only be run in Innovus Common UI mode.
#
################################################################################

      regexp {\d\d} [get_db program_version] major_version
      if { $major_version < 19 } {
        error "Innovus version must be 19 or higher."
      }
    

      set _t0 [clock seconds]
      puts [format  {%%%s Begin Genus to Innovus Setup (%s)} \# [clock format $_t0 -format {%m/%d %H:%M:%S}]]
    
set_db read_physical_allow_multiple_port_pin_without_must_join true
set_db must_join_all_ports true
set_db timing_cap_unit 1pf
set_db timing_time_unit 1ns


# Design Import
################################################################################
## Reading FlowKit settings file
source /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.flowkit_settings.tcl

source /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.invs_init.tcl
update_analysis_view -name AV_SS_M40 -constraint_mode FUNC -latency_file /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.AV_SS_M40_latency.sdc
update_analysis_view -name AV_SS_125 -constraint_mode FUNC -latency_file /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.AV_SS_125_latency.sdc

# Reading metrics file
################################################################################
read_metric -id current /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.metrics.json

## Reading common preserve file for dont_touch and dont_use preserve settings
source -quiet /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.preserve.tcl



# Mode Setup
################################################################################
source /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.mode


# MSV Setup
################################################################################

# Reading write_name_mapping file
################################################################################

      if { [is_attribute -obj_type port original_name] &&
           [is_attribute -obj_type pin original_name] &&
           [is_attribute -obj_type pin is_phase_inverted]} {
        source /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.wnm_attrs.tcl
      }
    

# Reading NDR file
source /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.ndr.tcl

# Reading minimum routing layer data file
################################################################################
eval_legacy {gpsPrivate::readMinLayerCstr -file /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.min_layer} 

eval_legacy {set edi_pe::pegConsiderMacroLayersUnblocked 1}
eval_legacy {set edi_pe::pegPreRouteWireWidthBasedDensityCalModel 1}

      set _t1 [clock seconds]
      puts [format  {%%%s End Genus to Innovus Setup (%s, real=%s)} \# [clock format $_t1 -format {%m/%d %H:%M:%S}] [clock format [expr {28800 + $_t1 - $_t0}] -format {%H:%M:%S}]]
    
