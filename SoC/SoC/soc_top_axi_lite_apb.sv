module soc_top_axi_lite_apb
  import addr_map_pkg::*;
(
  input  logic clk,
  input  logic rst,                       // ACTIVE-HIGH

  // GPIO (32 in the core, 16 have pads)
  input  logic [31:0] gpio_in_i,
  output logic [31:0] gpio_out_o,
  output logic [31:0] gpio_dir_o,         // 1 = output
  output logic [31:0] gpio_padcfg_o,      // bit i = pull enable for GPIO i

  // SPI / QSPI
  output logic        spi_flash_clk_o,
  output logic        spi_flash_csn_o,
  output logic [3:0]  spi_flash_sdo_o,
  input  logic [3:0]  spi_flash_sdi_i,
  output logic [3:0]  spi_flash_oen_o,    // ACTIVE-LOW output enable per data pad

  // I2C
  input  logic scl_pad_i,
  output logic scl_pad_o,
  output logic scl_padoen_o,
  input  logic sda_pad_i,
  output logic sda_pad_o,
  output logic sda_padoen_o,

  // UART
  input  logic uart_rx_i,
  output logic uart_tx_o
);
  AXI_LITE #(
    .AXI_ADDR_WIDTH(32),
    .AXI_DATA_WIDTH(32))
  core_lite_bus();

  logic irq_valid;
  logic spi_irq;

  corerv_axi_lite_top corerv_i (
    .clk(clk),
    .rst(rst),
    .irq_valid_i(irq_valid),
    .irq_ack_o(),
    .irq_id_o(),
    .core_axi_lite_master(core_lite_bus)
  );

  addr_rule_t [5:0] addr_map;
  assign addr_map[0] = GPIO_RULE;
  assign addr_map[1] = TIMER_RULE;
  assign addr_map[2] = SPI_RULE;
  assign addr_map[3] = I2C_RULE;
  assign addr_map[4] = UART_RULE;
  assign addr_map[5] = INTC_RULE;

  logic [31:0] paddr, pwdata;
  logic [2:0]  pprot;
  logic [5:0]  pselx, pready, pslverr;
  logic [5:0][31:0] prdata;
  logic penable, pwrite;
  logic [3:0] pstrb;

  axi_lite_to_apb_intf #(
    .NoApbSlaves(6),
    .NoRules(6),
    .AddrWidth(32),
    .DataWidth(32),
    .PipelineRequest (1'b1),
    .PipelineResponse(1'b1),
    .rule_t(addr_rule_t)
  )
  i_axi_lite_to_apb (
    .clk_i(clk),
    .rst_ni(~rst),
    .slv(core_lite_bus),
    .paddr_o(paddr),
    .pprot_o(pprot),
    .pselx_o(pselx),
    .penable_o(penable),
    .pwrite_o(pwrite),
    .pwdata_o(pwdata),
    .pstrb_o(pstrb),
    .pready_i(pready),
    .prdata_i(prdata),
    .pslverr_i(pslverr),
    .addr_map_i(addr_map)
  );

  logic gpio_irq, i2c_irq, uart_irq;
  logic [3:0] timer_irq;
  logic [1:0] spi_events;

  // CHANGE 1: Added 128-bit net to match apb_gpio's 128-bit gpio_padcfg port (fixes SpyGlass W110)
  logic [127:0] gpio_padcfg_raw;
  // CHANGE 2: Added 32-bit net for gpio_in_sync so the output port is not left open (fixes SpyGlass W287b)
  logic [31:0]  gpio_in_sync;

  apb_gpio i_gpio (
    .HCLK(clk),
    .HRESETn(~rst),
    .PADDR(paddr[11:0]),
    .PWDATA(pwdata),
    .PWRITE(pwrite),
    .PSEL(pselx[0]),
    .PENABLE(penable),
    .PRDATA(prdata[0]),
    .PREADY(pready[0]),
    .PSLVERR(pslverr[0]),
    .gpio_in(gpio_in_i),
    .gpio_in_sync(gpio_in_sync),     // CHANGE 2: Connected to internal net instead of open ()
    .gpio_out(gpio_out_o),
    .gpio_dir(gpio_dir_o),
    .gpio_padcfg(gpio_padcfg_raw),   // CHANGE 1: Connected full 128-bit bus (4 bits per GPIO)
    .interrupt(gpio_irq)
  );

  // CHANGE 3: Extract 1 pull-enable bit (LSB of each 4-bit slice) for each of the 32 GPIOs.
  // Upper 3 bits per GPIO (4*i+1 .. 4*i+3) are left unread for TSMC fixed-drive pads.
  genvar i;
  generate
    for (i = 0; i < 32; i++) begin : gen_gpio_padcfg
      assign gpio_padcfg_o[i] = gpio_padcfg_raw[4*i];
    end
  endgenerate

  apb_timer i_timer (
    .HCLK(clk),
    .HRESETn(~rst),
    .PADDR(paddr[11:0]),
    .PWDATA(pwdata),
    .PWRITE(pwrite),
    .PSEL(pselx[1]),
    .PENABLE(penable),
    .PRDATA(prdata[1]),
    .PREADY(pready[1]),
    .PSLVERR(pslverr[1]),
    .irq_o(timer_irq)
  );

  // ---------------------------------------------------------------------------
  // SPI / QSPI
  // spi_mode comes from the controller FSM: 00 STD, 01 QUAD_TX, 10 QUAD_RX
  // (idle = QUAD_RX). It only sets the direction of the four data pads.
  // ---------------------------------------------------------------------------
  logic [1:0] spi_mode;

  // spi_master_rx reads sdi0 in STANDARD mode (and sdi3..0 in quad mode), but on the
  // flash MISO (SO) is IO1. In standard mode IO0 is the MOSI output, so feeding sdi0
  // from the IO0 pad would read the chip's own MOSI back. Select IO1 in standard mode.
  logic spi_sdi0_sel;
  assign spi_sdi0_sel = (spi_mode == 2'b00) ? spi_flash_sdi_i[1] : spi_flash_sdi_i[0];

  apb_spi_master i_spi (
    .HCLK       (clk),
    .HRESETn    (~rst),

    // APB interface
    .PADDR      (paddr[11:0]),
    .PWDATA     (pwdata),
    .PWRITE     (pwrite),
    .PSEL       (pselx[2]),
    .PENABLE    (penable),
    .PRDATA     (prdata[2]),
    .PREADY     (pready[2]),
    .PSLVERR    (pslverr[2]),

    // SPI interrupt/events
    .events_o   (spi_events),

    // SPI clock and mode
    .spi_clk    (spi_flash_clk_o),
    .spi_mode   (spi_mode),

    // Chip select: only CS0 is used
    .spi_csn0   (spi_flash_csn_o),
    .spi_csn1   (),
    .spi_csn2   (),
    .spi_csn3   (),

    // Four data outputs
    .spi_sdo0   (spi_flash_sdo_o[0]),
    .spi_sdo1   (spi_flash_sdo_o[1]),
    .spi_sdo2   (spi_flash_sdo_o[2]),
    .spi_sdo3   (spi_flash_sdo_o[3]),

    // Four data inputs
    .spi_sdi0   (spi_sdi0_sel),
    .spi_sdi1   (spi_flash_sdi_i[1]),
    .spi_sdi2   (spi_flash_sdi_i[2]),
    .spi_sdi3   (spi_flash_sdi_i[3])
  );

  // Pad output enables, ACTIVE-LOW (0 = pad drives, 1 = pad listens)
  always_comb begin
    spi_flash_oen_o = 4'b1110;                              // STD: IO0 out (MOSI), IO1..3 in
    if      (spi_mode == 2'b01) spi_flash_oen_o = 4'b0000;  // QUAD_TX: all out
    else if (spi_mode == 2'b10) spi_flash_oen_o = 4'b1111;  // QUAD_RX and idle: all in
  end

  apb_i2c i_i2c (
    .HCLK(clk),
    .HRESETn(~rst),
    .PADDR(paddr[11:0]),
    .PWDATA(pwdata),
    .PWRITE(pwrite),
    .PSEL(pselx[3]),
    .PENABLE(penable),
    .PRDATA(prdata[3]),
    .PREADY(pready[3]),
    .PSLVERR(pslverr[3]),
    .interrupt_o(i2c_irq),
    .scl_pad_i(scl_pad_i),
    .scl_pad_o(scl_pad_o),
    .scl_padoen_o(scl_padoen_o),
    .sda_pad_i(sda_pad_i),
    .sda_pad_o(sda_pad_o),
    .sda_padoen_o(sda_padoen_o)
  );

  apb_uart_sv i_uart (
    .CLK(clk),
    .RSTN(~rst),
    .PADDR(paddr[11:0]),
    .PWDATA(pwdata),
    .PWRITE(pwrite),
    .PSEL(pselx[4]),
    .PENABLE(penable),
    .PRDATA(prdata[4]),
    .PREADY(pready[4]),
    .PSLVERR(pslverr[4]),
    .rx_i(uart_rx_i),
    .tx_o(uart_tx_o),
    .event_o(uart_irq)
  );

  assign spi_irq = |spi_events;      // SPI tx/rx event OR end-of-transfer -> one line

  apb_interrupt i_interrupt (
    .HCLK     (clk),
    .HRESETn  (~rst),
    .PADDR    (paddr[11:0]),
    .PWDATA   (pwdata),
    .PWRITE   (pwrite),
    .PSEL     (pselx[5]),
    .PENABLE  (penable),
    .PRDATA   (prdata[5]),
    .PREADY   (pready[5]),
    .PSLVERR  (pslverr[5]),

    .i2c      (i2c_irq),
    .spi      (spi_irq),
    .tc0      (timer_irq[1]),
    .to0      (timer_irq[0]),
    .tc1      (timer_irq[3]),
    .to1      (timer_irq[2]),
    .uart     (uart_irq),
    .gpio     (gpio_irq),

    .irq_valid(irq_valid)
  );

endmodule
