// =============================================================================
// iopads.v : chip top = TSMC 28nm TPHN28HPCPGV18 pad ring around soc_top_axi_lite_apb
//
//  44 pad cells = 28 signal + 16 supply, 11 per side.
//
//  Port names taken from the functional model tphn28hpcpgv18.v:
//    signal pad  : (I, OEN, REN, PAD, C)      OEN and REN are ACTIVE-LOW
//    PVDD1DGZ (VDD)      core VDD (0.9 V)     PVSS1DGZ (VSS)      core VSS
//    PVDD2DGZ (VDDPST)   IO VDD  (1.8 V)      PVSS2DGZ (VSSPST)   IO VSS
//    PVDD2POC (VDDPST)   power-on-control pad (counted as one of the 4 IO VDD)
//
//  _V_G cells on TOP/BOTTOM sides (placed unrotated: LEF SYMMETRY X Y, no R90),
//  _H_G cells on LEFT/RIGHT sides (rotated by PD: LEF SYMMETRY X Y R90).
//  Both are SIZE 20 x 110 in the LEF, so only the rotatable cell can go on the
//  left and right edges.
//
//  Supply pad ports are left open: the PD tool connects them to the rails
//  with global connect. Always use NAMED port connections.
//
//  Pad order per side = placement plan:
//    TOP    : G0 G1 CVSS CVDD IOVSS CLK IOVDD RST G2 G3 G4
//    RIGHT  : G5 G6 G7 IOVSS IOVDD G8 G9 CVSS CVDD G10 G11
//    BOTTOM : G12 CVDD CVSS IOVSS SCK CS IO0 IO1 IOVDD IO2 IO3
//    LEFT   : TX RX G13 SDA IOVSS SCL POC CVSS CVDD G14 G15
// =============================================================================
module iopads (
    // clock / reset
    inout        PAD_clk,
    inout        PAD_rst_n,
    // UART
    inout        PAD_uart_tx,
    inout        PAD_uart_rx,
    // I2C
    inout        PAD_i2c_sda,
    inout        PAD_i2c_scl,
    // SPI / QSPI (6 shared pads)
    inout        PAD_spi_sck,
    inout        PAD_spi_cs,
    inout  [3:0] PAD_spi_io,
    // GPIO
    inout [15:0] PAD_gpio
);

    // ---------------- core-side nets (0.9 V side of the pads) ----------------
    wire        clk_i, rst_n_i;
    wire        uart_tx_o, uart_rx_i;
    wire        scl_pad_i, scl_pad_o, scl_padoen_o;   // padoen is ACTIVE-LOW (same as OEN)
    wire        sda_pad_i, sda_pad_o, sda_padoen_o;
    wire        spi_flash_clk_o, spi_flash_csn_o;
    wire  [3:0] spi_flash_sdo_o, spi_flash_sdi_i, spi_flash_oen_o;   // oen ACTIVE-LOW, built inside the core top
    wire [31:0] core_gpio_out, core_gpio_dir;         // core has 32 GPIO, only 16 have pads
    wire [15:0] gpio_o, gpio_oe, gpio_padcfg, gpio_i;  // oe and padcfg (PE) are active-high here
    assign gpio_o  = core_gpio_out[15:0];
    assign gpio_oe = core_gpio_dir[15:0];             // apb_gpio: dir=1 means output
    wire [31:0] core_gpio_padcfg;                      // 1 PE bit per GPIO, from apb_gpio
    assign gpio_padcfg = core_gpio_padcfg[15:0];       // 1 = pull-down enabled (REN=~PE), reset value 1


    // ================ 2-FF Reset Synchronizer (G3 3.12 / 3.15) ================
    // Asynchronous assert (immediate on PAD_rst_n=0), synchronous de-assert on clk_i.
    logic [1:0] rst_sync_ff;
    logic       rst_sync_n;

    always_ff @(posedge clk_i or negedge rst_n_i) begin
        if (!rst_n_i) begin
            rst_sync_ff <= 2'b00;
        end else begin
            rst_sync_ff <= {rst_sync_ff[0], 1'b1};
        end
    end

    assign rst_sync_n = rst_sync_ff[1];


    
    // =========================== TOP side (V_G) ================================
    PDDW08SDGZ_V_G u_pad_gpio0 (.PAD(PAD_gpio[0]), .I(gpio_o[0]), .OEN(~gpio_oe[0]), .REN(~gpio_padcfg[0]), .C(gpio_i[0]));
    PDDW08SDGZ_V_G u_pad_gpio1 (.PAD(PAD_gpio[1]), .I(gpio_o[1]), .OEN(~gpio_oe[1]), .REN(~gpio_padcfg[1]), .C(gpio_i[1]));
    PVSS1DGZ_V_G   u_top_cvss  (.VSS());
    PVDD1DGZ_V_G   u_top_cvdd  (.VDD());
    PVSS2DGZ_V_G   u_top_iovss (.VSSPST());
    // clock: input only, plain input (no Schmitt), pull-down so it is never X
    PDDW12DGZ_V_G  u_pad_clk   (.PAD(PAD_clk), .I(1'b0), .OEN(1'b1), .REN(1'b0), .C(clk_i));
    PVDD2DGZ_V_G   u_top_iovdd (.VDDPST());
    // reset: input only, Schmitt, pull-up so a floating pin means "not in reset"
    PDUW12SDGZ_V_G u_pad_rst_n (.PAD(PAD_rst_n), .I(1'b0), .OEN(1'b1), .REN(1'b0), .C(rst_n_i));
    PDDW08SDGZ_V_G u_pad_gpio2 (.PAD(PAD_gpio[2]), .I(gpio_o[2]), .OEN(~gpio_oe[2]), .REN(~gpio_padcfg[2]), .C(gpio_i[2]));
    PDDW08SDGZ_V_G u_pad_gpio3 (.PAD(PAD_gpio[3]), .I(gpio_o[3]), .OEN(~gpio_oe[3]), .REN(~gpio_padcfg[3]), .C(gpio_i[3]));
    PDDW08SDGZ_V_G u_pad_gpio4 (.PAD(PAD_gpio[4]), .I(gpio_o[4]), .OEN(~gpio_oe[4]), .REN(~gpio_padcfg[4]), .C(gpio_i[4]));

    // ========================== RIGHT side (H_G) ===============================
    PDDW08SDGZ_H_G u_pad_gpio5  (.PAD(PAD_gpio[5]),  .I(gpio_o[5]),  .OEN(~gpio_oe[5]),  .REN(~gpio_padcfg[5]),  .C(gpio_i[5]));
    PDDW08SDGZ_H_G u_pad_gpio6  (.PAD(PAD_gpio[6]),  .I(gpio_o[6]),  .OEN(~gpio_oe[6]),  .REN(~gpio_padcfg[6]),  .C(gpio_i[6]));
    PDDW08SDGZ_H_G u_pad_gpio7  (.PAD(PAD_gpio[7]),  .I(gpio_o[7]),  .OEN(~gpio_oe[7]),  .REN(~gpio_padcfg[7]),  .C(gpio_i[7]));
    PVSS2DGZ_H_G   u_rgt_iovss  (.VSSPST());
    PVDD2DGZ_H_G   u_rgt_iovdd  (.VDDPST());
    PDDW08SDGZ_H_G u_pad_gpio8  (.PAD(PAD_gpio[8]),  .I(gpio_o[8]),  .OEN(~gpio_oe[8]),  .REN(~gpio_padcfg[8]),  .C(gpio_i[8]));
    PDDW08SDGZ_H_G u_pad_gpio9  (.PAD(PAD_gpio[9]),  .I(gpio_o[9]),  .OEN(~gpio_oe[9]),  .REN(~gpio_padcfg[9]),  .C(gpio_i[9]));
    PVSS1DGZ_H_G   u_rgt_cvss   (.VSS());
    PVDD1DGZ_H_G   u_rgt_cvdd   (.VDD());
    PDDW08SDGZ_H_G u_pad_gpio10 (.PAD(PAD_gpio[10]), .I(gpio_o[10]), .OEN(~gpio_oe[10]), .REN(~gpio_padcfg[10]), .C(gpio_i[10]));
    PDDW08SDGZ_H_G u_pad_gpio11 (.PAD(PAD_gpio[11]), .I(gpio_o[11]), .OEN(~gpio_oe[11]), .REN(~gpio_padcfg[11]), .C(gpio_i[11]));

    // ========================== BOTTOM side (V_G) ==============================
    PDDW08SDGZ_V_G u_pad_gpio12 (.PAD(PAD_gpio[12]), .I(gpio_o[12]), .OEN(~gpio_oe[12]), .REN(~gpio_padcfg[12]), .C(gpio_i[12]));
    PVDD1DGZ_V_G   u_bot_cvdd   (.VDD());
    PVSS1DGZ_V_G   u_bot_cvss   (.VSS());
    PVSS2DGZ_V_G   u_bot_iovss  (.VSSPST());
    // SPI clock: output only, plain cell (input path unused)
    PDDW12DGZ_V_G  u_pad_spi_sck (.PAD(PAD_spi_sck), .I(spi_flash_clk_o), .OEN(1'b0), .REN(1'b1), .C());
    // SPI chip select: output only, pull-up ON (only matters while the pad driver is off, e.g. at power-up)
    PDUW12DGZ_V_G  u_pad_spi_cs  (.PAD(PAD_spi_cs), .I(spi_flash_csn_o), .OEN(1'b0), .REN(1'b0), .C());
    // QSPI data pads: bidirectional, Schmitt, pull-up ON (keeps WP#/HOLD# high in standard SPI)
    // Direction per pad comes from the core (spi_flash_oen_o, active-low)
    PDUW12SDGZ_V_G u_pad_spi_io0 (.PAD(PAD_spi_io[0]), .I(spi_flash_sdo_o[0]), .OEN(spi_flash_oen_o[0]), .REN(1'b0), .C(spi_flash_sdi_i[0]));
    PDUW12SDGZ_V_G u_pad_spi_io1 (.PAD(PAD_spi_io[1]), .I(spi_flash_sdo_o[1]), .OEN(spi_flash_oen_o[1]), .REN(1'b0), .C(spi_flash_sdi_i[1]));
    PVDD2DGZ_V_G   u_bot_iovdd   (.VDDPST());
    PDUW12SDGZ_V_G u_pad_spi_io2 (.PAD(PAD_spi_io[2]), .I(spi_flash_sdo_o[2]), .OEN(spi_flash_oen_o[2]), .REN(1'b0), .C(spi_flash_sdi_i[2]));
    PDUW12SDGZ_V_G u_pad_spi_io3 (.PAD(PAD_spi_io[3]), .I(spi_flash_sdo_o[3]), .OEN(spi_flash_oen_o[3]), .REN(1'b0), .C(spi_flash_sdi_i[3]));

    // =========================== LEFT side (H_G) ===============================
    // UART TX: output only, idles high
    PDUW12DGZ_H_G  u_pad_uart_tx (.PAD(PAD_uart_tx), .I(uart_tx_o), .OEN(1'b0), .REN(1'b1), .C());
    // UART RX: input only, Schmitt, pull-up so a floating line idles high
    PDUW12SDGZ_H_G u_pad_uart_rx (.PAD(PAD_uart_rx), .I(1'b0), .OEN(1'b1), .REN(1'b0), .C(uart_rx_i));
    PDDW08SDGZ_H_G u_pad_gpio13  (.PAD(PAD_gpio[13]), .I(gpio_o[13]), .OEN(~gpio_oe[13]), .REN(~gpio_padcfg[13]), .C(gpio_i[13]));
    // I2C: open-drain emulation. Core gives sda_pad_o (always 0) and an ACTIVE-LOW
    // padoen, so both connect straight to I and OEN, no inversion.
    PDUW12SDGZ_H_G u_pad_i2c_sda (.PAD(PAD_i2c_sda), .I(sda_pad_o), .OEN(sda_padoen_o), .REN(1'b0), .C(sda_pad_i));
    PVSS2DGZ_H_G   u_lft_iovss   (.VSSPST());
    PDUW12SDGZ_H_G u_pad_i2c_scl (.PAD(PAD_i2c_scl), .I(scl_pad_o), .OEN(scl_padoen_o), .REN(1'b0), .C(scl_pad_i));
    // power-on-control pad, counted as one of the 4 IO VDD pads
    PVDD2POC_H_G   u_lft_poc     (.VDDPST());
    PVSS1DGZ_H_G   u_lft_cvss    (.VSS());
    PVDD1DGZ_H_G   u_lft_cvdd    (.VDD());
    PDDW08SDGZ_H_G u_pad_gpio14  (.PAD(PAD_gpio[14]), .I(gpio_o[14]), .OEN(~gpio_oe[14]), .REN(~gpio_padcfg[14]), .C(gpio_i[14]));
    PDDW08SDGZ_H_G u_pad_gpio15  (.PAD(PAD_gpio[15]), .I(gpio_o[15]), .OEN(~gpio_oe[15]), .REN(~gpio_padcfg[15]), .C(gpio_i[15]));

    // ============================== SoC core =================================
    // Real ports of soc_top_axi_lite_apb. The core reset is ACTIVE-HIGH (rst),
    // the pad is active-low (rst_n), hence the inversion.
    soc_top_axi_lite_apb u_core (
        .clk             (clk_i),
        .rst_n            (rst_sync_n),
        .gpio_in_i       ({16'b0, gpio_i}),
        .gpio_out_o      (core_gpio_out),
        .gpio_dir_o      (core_gpio_dir),
        .gpio_padcfg_o   (core_gpio_padcfg),
        .spi_flash_clk_o (spi_flash_clk_o),
        .spi_flash_csn_o (spi_flash_csn_o),
        .spi_flash_sdo_o (spi_flash_sdo_o),
        .spi_flash_sdi_i (spi_flash_sdi_i),
        .spi_flash_oen_o (spi_flash_oen_o),
        .scl_pad_i       (scl_pad_i),
        .scl_pad_o       (scl_pad_o),
        .scl_padoen_o    (scl_padoen_o),
        .sda_pad_i       (sda_pad_i),
        .sda_pad_o       (sda_pad_o),
        .sda_padoen_o    (sda_padoen_o),
        .uart_rx_i       (uart_rx_i),
        .uart_tx_o       (uart_tx_o)
    );

endmodule
