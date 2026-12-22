################################################################################
#
# Init setup file
# Created by Genus(TM) Synthesis Solution on 12/22/2026 12:14:41
#
################################################################################

      if { ![is_common_ui_mode] } {
        error "This script must be loaded into an 'innovus -stylus' session."
      }
    


read_mmmc /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.mmmc.tcl

read_netlist /home/user1/1TOPS/kowsalya/synthesis/22-12-26/outputs/iopads.v

init_design -skip_sdc_read
