# ============================================================
# Revital-X-SoC : SpyGlass CDC & RDC Setup 
# Top Module    : iopads (wraps soc_top_axi_lite_apb + pad ring)
# Technology    : TSMC 28nm (ROM, SRAM, TPHN28HPCPGV18 IO pads)
# ============================================================

# Create/overwrite SpyGlass CDC/RDC project directory
new_project /home/user1/1TOPS/kowsalya/cdc_rdc_check/reports/spyglass_cdc_rdc7 -force

# Saves project automatically
set_option auto_save yes
# Enable SystemVerilog-2009 parsing
set_option enableSV09 yes

# Set chip-level top module
set_option top iopads

# Prefer Verilog stubs over .lib for cells defined in both (needed for supply pads)
set_option prefer_tech_lib no

# ------------------------------------------------------------
# RTL Sources & SpyGlass-Only Supply Pad Stubs
# ------------------------------------------------------------
read_file -type sourcelist /home/user1/1TOPS/kowsalya/cdc_rdc_check/src/flist/rtl.f
read_file -type verilog    /home/user1/1TOPS/kowsalya/cdc_rdc_check/supply_pad_stubs.v
#read_file -type awl /home/user1/1TOPS/kowsalya/cdc_rdc_check/scripts/cdc_rdc_waivers.awl

set_option stop { \
    PVDD1DGZ_V_G PVDD1DGZ_H_G \
    PVSS1DGZ_V_G PVSS1DGZ_H_G \
    PVDD2DGZ_V_G PVDD2DGZ_H_G \
    PVSS2DGZ_V_G PVSS2DGZ_H_G \
    PVDD2POC_H_G \
}

# ------------------------------------------------------------
# TSMC 28nm Technology Libraries (NLDM .lib)
# ------------------------------------------------------------
set_option enable_gateslib_autocompile yes

read_file -type gateslib /home/install/pdk/ROM/tsn28hpcprom_20120200_130a/TSMCHOME/sram/Compiler/tsn28hpcprom_20120200_130a/ts3n28hpcpa1024x32m8fbs_130a/NLDM/ts3n28hpcpa1024x32m8fbs_130a_tt0p9v25c.lib
read_file -type gateslib /home/install/pdk/SRAM_Compiler/tsn28hpcpd127spsram_20120200_180a/TSMCHOME/sram/Compiler/tsn28hpcpd127spsram_20120200_180a/ts1n28hpcphvtb8192x32m4swbaso_180a/NLDM/ts1n28hpcphvtb8192x32m4swbaso_180a_tt0p9v25c.lib
read_file -type gateslib /home/install/pdk/Standard_IO/tphn28hpcpgv18_170d/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tphn28hpcpgv18_170a/tphn28hpcpgv18tt0p9v1p8v25c.lib

# ------------------------------------------------------------
# Clock & Reset Constraints (SGDC)
# ------------------------------------------------------------
read_file -type sgdc /home/user1/1TOPS/kowsalya/cdc_rdc_check/scripts/soc_cdc.sgdc

# ------------------------------------------------------------
# Methodology & CDC / RDC Goals
# ------------------------------------------------------------
current_methodology /home/install/synopsys_tools/spyglass/spyglass/U-2023.03-SP2/SPYGLASS_HOME/GuideWare/2023.03/block/rtl_handoff

# 1. Clock/reset constraint sanity check
current_goal cdc/cdc_setup_check
run_goal

# 2. Structural CDC verification
current_goal cdc/cdc_verify_struct
run_goal

# 3. Structural RDC verification (check available goals in GuideWare if name differs)
current_goal rdc/rdc_verify_struct
run_goal

save_project
exit
