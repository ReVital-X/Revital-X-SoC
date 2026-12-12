`timescale 1ns/1ps

module control_unit_tb;

    // ============================================================
    // INPUTS
    // ============================================================

    reg  [6:0] opcode;
    reg  [2:0] funct3;
    reg        funct7_5;
    reg        funct7_0;

    // ============================================================
    // OUTPUTS
    // ============================================================

    wire       RegWrite;
    wire [1:0] MemtoReg;
    wire       MemWrite;
    wire       MemRead;
    wire       ALUSrc;
    wire       Lui;
    wire [3:0] ALUControl;
    wire       Jump;
    wire       Branch;
    wire       Mul;
    wire M_ctrl;
    // ============================================================
    // DUT
    // ============================================================

    Control_Unit dut (

        .opcode(opcode),
        .funct3(funct3),
        .funct7_5(funct7_5),
        .funct7_0(funct7_0),

        .RegWrite(RegWrite),
        .MemtoReg(MemtoReg),
        .MemWrite(MemWrite),
        .MemRead(MemRead),
        .ALUSrc(ALUSrc),
        .Lui(Lui),
        .ALUControl(ALUControl),
        .Jump(Jump),
        .Branch(Branch),
        .Mul(Mul),
        .M_ctrl(M_ctrl)
    );

    // ============================================================
    // TASK : RUN TEST
    // ============================================================

    task run_test;

        input [6:0] in_opcode;
        input [2:0] in_funct3;
        input       in_funct7_5;
        input       in_funct7_0;

        // Expected outputs
        input exp_RegWrite;
        input [1:0] exp_MemtoReg;
        input exp_MemWrite;
        input exp_MemRead;
        input exp_ALUSrc;
        input exp_Lui;
        input [3:0] exp_ALUControl;
        input exp_Jump;
        input exp_Branch;
        input exp_Mul;
        input exp_M_ctrl;

        begin

            // ================================================
            // APPLY INPUTS
            // ================================================

            opcode   = in_opcode;
            funct3   = in_funct3;
            funct7_5 = in_funct7_5;
            funct7_0 = in_funct7_0;

            #5;

            // ================================================
            // DISPLAY INPUTS
            // ================================================

            $display("\n================================================");

            $display("OPCODE    = %b", opcode);
            $display("FUNCT3    = %b", funct3);
            $display("FUNCT7_5  = %b", funct7_5);
            $display("FUNCT7_0  = %b", funct7_0);

            // ================================================
            // CHECK OUTPUTS
            // ================================================

            if (
                RegWrite !== exp_RegWrite ||
                MemtoReg !== exp_MemtoReg ||
                MemWrite !== exp_MemWrite ||
                MemRead  !== exp_MemRead  ||
                ALUSrc   !== exp_ALUSrc   ||
                Lui      !== exp_Lui      ||
                ALUControl  !== ALUControl  ||
                Jump     !== exp_Jump     ||
                Branch   !== exp_Branch   ||
                Mul      !== exp_Mul      ||
                M_ctrl !== exp_M_ctrl
            )
            begin

                $display("STATUS = FAIL");

                $display("\nEXPECTED:");
                $display("RegWrite = %b", exp_RegWrite);
                $display("MemtoReg = %b", exp_MemtoReg);
                $display("MemWrite = %b", exp_MemWrite);
                $display("MemRead  = %b", exp_MemRead);
                $display("ALUSrc   = %b", exp_ALUSrc);
                $display("Lui      = %b", exp_Lui);
                $display("ALUControl  = %b", exp_ALUControl);
                $display("Jump     = %b", exp_Jump);
                $display("Branch   = %b", exp_Branch);
                $display("Mul      = %b", exp_Mul);
                $display("M_ctrl = %b", exp_M_ctrl);

                $display("\nDUT OUTPUT:");
                $display("RegWrite = %b", RegWrite);
                $display("MemtoReg = %b", MemtoReg);
                $display("MemWrite = %b", MemWrite);
                $display("MemRead  = %b", MemRead);
                $display("ALUSrc   = %b", ALUSrc);
                $display("Lui      = %b", Lui);
                $display("ALUControl  = %b", ALUControl);
                $display("Jump     = %b", Jump);
                $display("Branch   = %b", Branch);
                $display("Mul      = %b", Mul);
                $display("M_ctrl = %b", M_ctrl);
            end

            else begin

                $display("STATUS = PASS");

            end

            $display("================================================");

        end

    endtask

    // ============================================================
    // INITIAL BLOCK
    // ============================================================

    initial begin

        // ========================================================
        // WAVEFORM
        // ========================================================

        $dumpfile("control_unit.vcd");
        $dumpvars(0, control_unit_tb);

        // ========================================================
        // INITIALIZATION
        // ========================================================

        opcode   = 0;
        funct3   = 0;
        funct7_5 = 0;
        funct7_0 = 0;

        #10;

        // ========================================================
        // LOAD INSTRUCTION
        // ========================================================

        run_test(
            7'b0000011,
            3'b000,
            0,
            0,

            1,      // RegWrite
            2'b01,  // MemtoReg
            0,      // MemWrite
            1,      // MemRead
            1,      // ALUSrc
            0,      // Lui
            4'b0000,// ALUControl
            0,      // Jump
            0,      // Branch
            0,       // Mul
            0
        );

        // ========================================================
        // STORE INSTRUCTION
        // ========================================================

        run_test(
            7'b0100011,
            3'b000,
            0,
            0,

            0,
            2'b11,
            1,
            0,
            1,
            0,
            4'b0000,
            0,
            0,
            0,
            0
        );

        // ========================================================
        // R-TYPE ADD
        // ========================================================

        run_test(
            7'b0110011,
            3'b000,
            0,
            0,

            1,
            2'b00,
            0,
            0,
            0,
            0,
            4'b0000,
            0,
            0,
            0,
            0
        );

        // ========================================================
        // R-TYPE SUB
        // ========================================================

        run_test(
            7'b0110011,
            3'b000,
            1,
            0,

            1,
            2'b00,
            0,
            0,
            0,
            0,
            4'b1000,
            0,
            0,
            0,
            0
        );

        // ========================================================
        // R-TYPE MUL
        // ========================================================

        run_test(
            7'b0110011,
            3'b000,
            0,
            1,

            1,
            2'b00,
            0,
            0,
            0,
            0,
            4'b0000,
            0,
            0,
            1,
            0
        );

        // ========================================================
        // BRANCH BEQ
        // ========================================================

        run_test(
            7'b1100011,
            3'b000,
            0,
            0,

            0,
            2'b11,
            0,
            0,
            0,
            0,
            4'b0000,
            0,
            1,
            0,
            0
        );

        // ========================================================
        // BRANCH BNE
        // ========================================================

        run_test(
            7'b1100011,
            3'b001,
            0,
            0,

            0,
            2'b11,
            0,
            0,
            0,
            0,
            4'b0001,
            0,
            1,
            0,
            0
        );

        // ========================================================
        // I-TYPE ADDI
        // ========================================================

        run_test(
            7'b0010011,
            3'b000,
            0,
            0,

            1,
            2'b00,
            0,
            0,
            1,
            0,
            4'b0000,
            0,
            0,
            0,
            0
        );

        // ========================================================
        // JAL
        // ========================================================

        run_test(
            7'b1101111,
            3'b000,
            0,
            0,

            1,
            2'b10,
            0,
            0,
            0,
            0,
            4'b0000,
            1,
            0,
            0,
            0
        );

        // ========================================================
        // JALR
        // ========================================================

        run_test(
            7'b1100111,
            3'b000,
            0,
            0,

            1,
            2'b10,
            0,
            0,
            1,
            0,
            4'b0000,
            1,
            0,
            0,
            0
        );

        // ========================================================
        // LUI
        // ========================================================

        run_test(
            7'b0110111,
            3'b000,
            0,
            0,

            1,
            2'b00,
            0,
            0,
            0,
            1,
            4'b0000,
            0,
            0,
            0,
            0
        );

        // ========================================================
        // AUIPC
        // ========================================================

        run_test(
            7'b0010111,
            3'b000,
            0,
            0,

            1,
            2'b00,
            0,
            0,
            1,
            1,
            4'b0000,
            0,
            0,
            0,
            0
        );

        // ========================================================
        // INVALID OPCODE
        // ========================================================

        run_test(
            7'b1111111,
            3'b111,
            1,
            1,

            0,
            2'b11,
            0,
            0,
            0,
            0,
            4'b0000,
            0,
            0,
            0,
            0
        );

        // ========================================================
        // INVALID MUL CASE
        // MUL SHOULD NOT ASSERT FOR I-TYPE
        // ========================================================

        run_test(
            7'b0010011,
            3'b000,
            0,
            1,

            1,
            2'b00,
            0,
            0,
            1,
            0,
            4'b0000,
            0,
            0,
            0,
            0
        );

        // ========================================================
        // ALL BRANCH TYPES
        // ========================================================

        run_test(7'b1100011,3'b000,0,0,0,2'b11,0,0,0,0,4'b0000,0,1,0,0);
        run_test(7'b1100011,3'b001,0,0,0,2'b11,0,0,0,0,4'b0001,0,1,0,0);
        run_test(7'b1100011,3'b100,0,0,0,2'b11,0,0,0,0,4'b0100,0,1,0,0);
        run_test(7'b1100011,3'b101,0,0,0,2'b11,0,0,0,0,4'b0101,0,1,0,0);

         // INVALID MUL CASE
        // I-type should NOT activate Mul

        run_test(
            7'b0010011,
            3'b001,
            0,
            1,

            1,
            2'b00,
            0,
            0,
            1,
            0,
            4'b0001,
            0,
            0,
            0,
            1   // M_ctrl
        
        );
        
        // ========================================================
        // RANDOM TESTS
        // ========================================================

        repeat(20) begin

            opcode   = $random;
            funct3   = $random;
            funct7_5 = $random;
            funct7_0 = $random;

            #5;

            $display("Random Test Applied");

        end

        // ========================================================
        // FINAL MESSAGE
        // ========================================================

        $display("\n==============================================");
        $display("ALL CONTROL UNIT TESTCASES COMPLETED");
        $display("==============================================");

        #20;

        $finish;

    end

endmodule