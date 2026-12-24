################################################################################
#
# Init setup file
# Created by Genus(TM) Synthesis Solution on 12/24/2026 10:41:30
#
################################################################################

      if { ![is_common_ui_mode] } {
        error "This script must be loaded into an 'innovus -stylus' session."
      }
    


read_mmmc /home/user1/1TOPS/kowsalya/synthesis/run3/outputs/iopads.mmmc.tcl

read_netlist /home/user1/1TOPS/kowsalya/synthesis/run3/outputs/iopads.v

init_design -skip_sdc_read
