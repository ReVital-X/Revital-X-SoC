`timescale 1ns / 1ps
module Memory_Ctrl #(
     parameter INSTR_ADDR = 32'h8000_8000
)(
    input logic clk,
    input logic rst,
    input logic [31:0] Mem_Ctrl_PC,
    output logic boot_mode
);
logic boot_mode_q;

always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
        boot_mode_q <= 1'b1; // Start in boot mode
    end else if (Mem_Ctrl_PC >= INSTR_ADDR) begin
        boot_mode_q <= 1'b0;
    end
end

assign boot_mode = boot_mode_q && (Mem_Ctrl_PC < INSTR_ADDR);
endmodule
