`timescale 1ns / 1ps
module sp_ram
  #(
    parameter ADDR_WIDTH = 8,
    parameter DATA_WIDTH = 32,
    parameter NUM_WORDS  = 256,
    // A word-per-line hexadecimal image.  Leave empty for an uninitialized RAM.
    parameter string INIT_FILE = ""
  )(
    // Clock and Reset
    input  logic                    clk,

    input  logic                    en_i,
    input  logic [ADDR_WIDTH-1:0]   addr_i,
    input  logic [DATA_WIDTH-1:0]   wdata_i,
    output logic [DATA_WIDTH-1:0]   rdata_o,
    input  logic                    we_i,
    input  logic [DATA_WIDTH/8-1:0] be_i
  );

  // A flat, word-addressed array is the RAM inference template recognised by
  // Vivado.  The former packed-byte array was implemented as tens of
  // thousands of flip-flops instead of using the Spartan-7 block RAMs.
  (* ram_style = "block" *)
  logic [DATA_WIDTH-1:0] mem [0:NUM_WORDS-1];

  integer i;

  // Vivado uses this initialization when inferring the FPGA memory.  The
  // condition keeps data RAMs and simulation-only RAMs uninitialized unless
  // their enclosing block explicitly supplies an image.
  initial begin
    if (INIT_FILE != "")
      $readmemh(INIT_FILE, mem);
  end

  always @(posedge clk)
  begin
    if (en_i && we_i)
    begin
      for (i = 0; i < DATA_WIDTH/8; i++) begin
        if (be_i[i])
          mem[addr_i][8*i +: 8] <= wdata_i[8*i +: 8];
      end
    end
    if(en_i)
      rdata_o <= mem[addr_i];
  end

endmodule
