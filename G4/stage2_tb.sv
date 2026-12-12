`timescale 1ns/1ps

module tb_stage2;

    // --------------------------------------------------------------------
    // Signals
    // --------------------------------------------------------------------

    reg clk;
    reg rst;

    reg [31:0] pc_in_2;
    reg [31:0] imm;
    reg [31:0] rs1_value;
    reg [31:0] rs2_value;

    reg [4:0] rs1;
    reg [4:0] rs2;
    reg [4:0] rd;

    reg [14:0] ctrl_s1;

    wire [31:0] exec_result;
    wire [4:0]  rd_out;
    wire [31:0] rs2_value_out;
    wire        branch_flush;
    wire [4:0]  ctrl_s2;
    wire [31:0] BranchAddr;
    wire [31:0] ALUResult;
    wire [31:0] pc_out_s2;
    wire        Jump;

    // --------------------------------------------------------------------
    // DUT
    // --------------------------------------------------------------------

    Stage2 dut (
        .clk(clk),
        .rst(rst),
        .pc_in_2(pc_in_2),
        .imm(imm),
        .rs1_value(rs1_value),
        .rs2_value(rs2_value),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .ctrl_s1(ctrl_s1),

        .exec_result(exec_result),
        .rd_out(rd_out),
        .rs2_value_out(rs2_value_out),
        .branch_flush(branch_flush),
        .ctrl_s2(ctrl_s2),
        .BranchAddr(BranchAddr),
        .ALUResult(ALUResult),
        .pc_out_s2(pc_out_s2),
        .Jump(Jump)
    );

    // --------------------------------------------------------------------
    // Clock Generation
    // --------------------------------------------------------------------

    always #5 clk = ~clk;

    // --------------------------------------------------------------------
    // Display Task
    // --------------------------------------------------------------------

    task display_outputs;
    begin

        $display("TIME = %0t", $time);

        $display("RS1 Value      = %0d", rs1_value);
        $display("RS2 Value      = %0d", rs2_value);
        $display("Immediate      = %0d", imm);

        $display("ALU Result     = %0d", ALUResult);
        $display("EXEC Result    = %0d", exec_result);

        $display("BranchAddr     = %0d", BranchAddr);

        $display("Branch Flush   = %b", branch_flush);
        $display("Jump           = %b", Jump);

        $display("RD OUT         = %0d", rd_out);

        $display("--------------------------------------------");

    end
    endtask

    // --------------------------------------------------------------------
    // Dumpfile
    // --------------------------------------------------------------------

    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_stage2);
    end

    // --------------------------------------------------------------------
    // Initial Block
    // --------------------------------------------------------------------

    initial begin

        clk = 0;
        rst = 1;

        pc_in_2   = 0;
        imm       = 0;
        rs1_value = 0;
        rs2_value = 0;

        rs1 = 0;
        rs2 = 0;
        rd  = 0;

        ctrl_s1 = 0;

        #10;
        rst = 0;

        // ================================================================
        // TEST 1 : ADD OPERATION
        // ================================================================

        $display("\nTEST 1 : ADD");

        rs1_value = 32'd10;
        rs2_value = 32'd20;

        /*
        RegWrite=1
        MemtoReg=00
        MemWrite=0
        MemRead=0
        ALUSrc=0
        Lui=0
        ALUControl=0000 (ADD)
        Jump=0
        Branch=0
        Mul=0
        M_ctrl=0
        */

        ctrl_s1 = 15'b1_00_0_0_0_0_0000_0_0_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 2 : SUBTRACTION
        // ================================================================

        $display("\nTEST 2 : SUB");

        rs1_value = 32'd50;
        rs2_value = 32'd15;

        ctrl_s1 = 15'b1_00_0_0_0_0_1000_0_0_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 3 : IMMEDIATE ADD
        // ================================================================

        $display("\nTEST 3 : ADDI");

        rs1_value = 32'd25;
        imm       = 32'd100;

        ctrl_s1 = 15'b1_00_0_0_1_0_0000_0_0_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 4 : LUI OPERATION
        // ================================================================

        $display("\nTEST 4 : LUI");

        imm = 32'h12345000;

        ctrl_s1 = 15'b1_00_0_0_1_1_0000_0_0_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 5 : BRANCH TAKEN
        // ================================================================

        $display("\nTEST 5 : BRANCH TAKEN");

        pc_in_2   = 32'd100;
        imm       = 32'd16;

        rs1_value = 32'd55;
        rs2_value = 32'd55;

        ctrl_s1 = 15'b0_00_0_0_0_0_1000_0_1_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 6 : BRANCH NOT TAKEN
        // ================================================================

        $display("\nTEST 6 : BRANCH NOT TAKEN");

        rs1_value = 32'd55;
        rs2_value = 32'd99;

        ctrl_s1 = 15'b0_00_0_0_0_0_1000_0_1_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 7 : JUMP OPERATION
        // ================================================================

        $display("\nTEST 7 : JUMP");

        ctrl_s1 = 15'b1_10_0_0_1_0_0000_1_0_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 8 : MULTIPLICATION
        // ================================================================

        $display("\nTEST 8 : MULTIPLICATION");

        rs1_value = 32'd12;
        rs2_value = 32'd13;

        ctrl_s1 = 15'b1_00_0_0_0_0_0000_0_0_1_0;

        #20;

        display_outputs();

        // ================================================================
        // TEST 9 : NEGATIVE RESULT
        // ================================================================

        $display("\nTEST 9 : NEGATIVE RESULT");

        rs1_value = 32'd10;
        rs2_value = 32'd20;

        ctrl_s1 = 15'b1_00_0_0_0_0_1000_0_0_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 10 : ZERO RESULT
        // ================================================================

        $display("\nTEST 10 : ZERO RESULT");

        rs1_value = 32'd25;
        rs2_value = 32'd25;

        ctrl_s1 = 15'b1_00_0_0_0_0_1000_0_0_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 11 : LARGE VALUES
        // ================================================================

        $display("\nTEST 11 : LARGE VALUES");

        rs1_value = 32'hFFFFFFFF;
        rs2_value = 32'd1;

        ctrl_s1 = 15'b1_00_0_0_0_0_0000_0_0_0_0;

        #10;

        display_outputs();

        // ================================================================
        // TEST 12 : CONTROL SIGNAL PROPAGATION
        // ================================================================

        $display("\nTEST 12 : CTRL SIGNAL CHECK");

        ctrl_s1 = 15'b1_01_1_1_0_0_0000_0_0_0_0;

        #10;

        $display("CTRL_S2 = %b", ctrl_s2);

        display_outputs();

        // ================================================================
        // FINISH
        // ================================================================

        #20;
        $finish;

    end

endmodule
