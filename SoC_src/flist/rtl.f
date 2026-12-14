
# ============================================================
# Revital-X-SoC : SpyGlass RTL File List
# Top module: iopads
# Technology: TSMC 28nm TPHN28HPCPGV18
# ============================================================

# Include directories
+incdir+./src/bus/axi_lite
+incdir+./src/bus/common_cells

# ------------------------------------------------------------
# 1. PACKAGE FILES - compile first
# ------------------------------------------------------------
./src/bus/common_cells/cc_pkg.sv
./src/bus/axi_lite/axi_pkg.sv
./src/bus/axi_lite/peripherals_pkg.sv
./src/SoC/addr_map_pkg.sv

# ------------------------------------------------------------
# 2. COMMON CELLS
# ------------------------------------------------------------
./src/bus/common_cells/cc_addr_decode.sv
./src/bus/common_cells/cc_addr_decode_dync.sv
./src/bus/common_cells/cc_fall_through_register.sv
./src/bus/common_cells/cc_fifo.sv
./src/bus/common_cells/cc_lzc.sv
./src/bus/common_cells/cc_onehot_to_bin.sv
./src/bus/common_cells/cc_rr_arb_tree.sv
./src/bus/common_cells/cc_spill_register.sv
./src/bus/common_cells/cc_spill_register_flushable.sv

# ------------------------------------------------------------
# 3. AXI-LITE BUS
# ------------------------------------------------------------
./src/bus/axi_lite/axi_intf.sv
./src/bus/axi_lite/axi_lite_to_apb.sv

# ------------------------------------------------------------
# 4. BRIDGE
# ------------------------------------------------------------
./src/bridge/core2axi_lite.sv
./src/bridge/corerv_axi_lite_top.sv

# ------------------------------------------------------------
# 5. PROCESSOR CORE
# ------------------------------------------------------------
./src/core/rtl/Control_Unit.sv
./src/core/rtl/CoreRV.sv
./src/core/rtl/LSU_RVX.sv
./src/core/rtl/Memory_Ctrl.sv
./src/core/rtl/Pipelined_M.sv
./src/core/rtl/Stage1.sv
./src/core/rtl/Stage2.sv
./src/core/rtl/alu.sv
./src/core/rtl/alu_in1_mux.sv
./src/core/rtl/alu_in2_mux.sv
./src/core/rtl/alu_mul_csr_mux.sv
./src/core/rtl/csr_register_file.sv
./src/core/rtl/csr_unit.sv
./src/core/rtl/data_ram.sv
./src/core/rtl/dp_ram.sv
./src/core/rtl/immediate_generator.sv
./src/core/rtl/instr_ram.sv
./src/core/rtl/interrupt_controller.sv
./src/core/rtl/memtoreg_mux.sv
./src/core/rtl/pc_mux.sv
./src/core/rtl/register_file.sv
./src/core/rtl/sp_ram.sv
./src/core/rtl/stall_controller.sv

# ------------------------------------------------------------
# 6. GPIO
# ------------------------------------------------------------
./src/peripherals/gpio/apb_gpio.sv

# ------------------------------------------------------------
# 7. I2C
# ------------------------------------------------------------
./src/peripherals/i2c/apb_i2c.sv
./src/peripherals/i2c/i2c_master_bit_ctrl.sv
./src/peripherals/i2c/i2c_master_byte_ctrl.sv

# ------------------------------------------------------------
# 8. INTERRUPT
# ------------------------------------------------------------
./src/peripherals/interrupt/apb_interrupt.sv

# ------------------------------------------------------------
# 9. SPI
# ------------------------------------------------------------
./src/peripherals/spi/apb_spi_master.sv
./src/peripherals/spi/spi_master_apb_if.sv
./src/peripherals/spi/spi_master_clkgen.sv
./src/peripherals/spi/spi_master_controller.sv
./src/peripherals/spi/spi_master_fifo.sv
./src/peripherals/spi/spi_master_rx.sv
./src/peripherals/spi/spi_master_tx.sv

# ------------------------------------------------------------
# 10. TIMER
# ------------------------------------------------------------
./src/peripherals/timer/apb_timer.sv
./src/peripherals/timer/timer.sv

# ------------------------------------------------------------
# 11. UART
# ------------------------------------------------------------
./src/peripherals/uart/apb_uart_sv.sv
./src/peripherals/uart/io_generic_fifo.sv
./src/peripherals/uart/uart_interrupt.sv
./src/peripherals/uart/uart_rx.sv
./src/peripherals/uart/uart_tx.sv

# ------------------------------------------------------------
# 12. SoC TOP
# ------------------------------------------------------------
./src/SoC/soc_top_axi_lite_apb.sv

# ------------------------------------------------------------
# 13. CHIP TOP / PAD RING
# ------------------------------------------------------------
#./src/SoC/iopads.sv

# ------------------------------------------------------------
# 14. TSMC 28nm PAD FUNCTIONAL MODEL
# ------------------------------------------------------------
#/home/install/pdk/Standard_IO/tphn28hpcpgv18_170d/TSMCHOME/digital/Front_End/verilog/tphn28hpcpgv18_110a/tphn28hpcpgv18.v

