module corerv_axi_lite_top (
  input logic clk,
  input logic rst,
  input  logic       irq_valid_i,
  output logic       irq_ack_o,
  output logic [4:0] irq_id_o,
  AXI_LITE.Master core_axi_lite_master
);
  logic [31:0] data_addr, data_wdata, data_rdata;
  logic        data_we, data_req, data_gnt, data_rvalid;
   logic        data_err;
  logic [3:0]  data_be;
  

    // .DATA_SIZE    (32'h0000_8000),// size of the data memory configured as 32KB
    // .EXTERNAL_ADDR(32'h4000_0000) // address of the external memory mapped peripherals

     CoreRV #(
    .BOOT_ADDR     (32'h0000_0000),
    .INSTR_ADDR    (32'h0000_1000) ,
    .DATA_ADDR     (32'h0000_9000),
    .DATA_SIZE     (32'h0000_8000),
    .EXTERNAL_ADDR (32'h4000_0000)
  ) core_i (
    .clk(clk), .rst(rst),
    .data_addr_o(data_addr), .data_wdata_o(data_wdata), .data_we_o(data_we),
    .data_req_o(data_req), .data_be_o(data_be),
    .data_rdata_i(data_rdata), .data_gnt_i(data_gnt), .data_rvalid_i(data_rvalid),
    .irq_i     ({20'd0, irq_valid_i, 11'd0}),.irq_ack_o (irq_ack_o),
    .irq_id_o  (irq_id_o)
  );

  core2axi_lite i_obi_to_axi_lite (
    .clk_i(clk), .rst_ni(~rst),
    .data_req_i(data_req), .data_gnt_o(data_gnt),
    .data_rvalid_o(data_rvalid), .data_rdata_o(data_rdata),
    .data_addr_i(data_addr), .data_we_i(data_we), .data_be_i(data_be),
    .data_wdata_i(data_wdata),
     .data_err_o(data_err),
    .master(core_axi_lite_master)
  );

endmodule
