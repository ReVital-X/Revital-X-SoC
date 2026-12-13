`timescale 1ns / 1ps

module alu_tb;

    // ---------------------------------------------------------
    // DUT Signals
    // ---------------------------------------------------------
    logic [31:0] a, b;
    logic [3:0]  Control;
    logic        branch;
    logic [31:0] result;
    logic        compare_out;

    int pass_count = 0;
    int fail_count = 0;
    int test_count = 0;

    // ---------------------------------------------------------
    // DUT Instantiation
    // ---------------------------------------------------------
    alu dut (
        .a           (a),
        .b           (b),
        .Control     (Control),
        .branch      (branch),
        .result      (result),
        .compare_out (compare_out)
    );

    // ---------------------------------------------------------
    // Functional Coverage (Checklist 4.4 & 4.5)
    // ---------------------------------------------------------
    covergroup alu_cg with function sample(
        logic        br,
        logic [3:0]  ctrl,
        logic [31:0] op_a,
        logic [31:0] op_b,
        logic        cmp_res
    );
        option.per_instance = 1;

        cp_branch: coverpoint br {
            bins alu_mode    = {1'b0};
            bins branch_mode = {1'b1};
        }

        cp_alu_op: coverpoint ctrl iff (!br) {
            bins ADD  = {4'b0000};
            bins SUB  = {4'b1000};
            bins XOR  = {4'b0100};
            bins OR   = {4'b0110};
            bins AND  = {4'b0111};
            bins SLL  = {4'b0001};
            bins SRL  = {4'b0101};
            bins SRA  = {4'b1101};
            bins SLT  = {4'b0010};
            bins SLTU = {4'b0011};
            bins OTHER_ALU = default;
        }

        cp_branch_op: coverpoint ctrl iff (br) {
            bins BEQ  = {4'b1000};
            bins BNE  = {4'b1001};
            bins BLT  = {4'b1100};
            bins BGE  = {4'b1101};
            bins BLTU = {4'b1110};
            bins BGEU = {4'b1111};
            bins OTHER_BR = default;
        }

        cp_a_corners: coverpoint op_a {
            bins zero     = {32'h0000_0000};
            bins all_ones = {32'hFFFF_FFFF}; // -1 signed
            bins max_pos  = {32'h7FFF_FFFF};
            bins min_neg  = {32'h8000_0000};
            bins normal   = default;
        }

        cp_b_corners: coverpoint op_b {
            bins zero     = {32'h0000_0000};
            bins all_ones = {32'hFFFF_FFFF}; // -1 signed
            bins max_pos  = {32'h7FFF_FFFF};
            bins min_neg  = {32'h8000_0000};
            bins normal   = default;
        }

        cp_shamt: coverpoint op_b[4:0] iff (!br && (ctrl inside {4'b0001, 4'b0101, 4'b1101})) {
            bins sh_0  = {5'd0};
            bins sh_1  = {5'd1};
            bins sh_16 = {5'd16};
            bins sh_31 = {5'd31};
            bins sh_other = default;
        }

        cp_shift_ops: coverpoint ctrl iff (!br && (ctrl inside {4'b0001, 4'b0101, 4'b1101})) {
            bins SLL = {4'b0001};
            bins SRL = {4'b0101};
            bins SRA = {4'b1101};
        }

        cross_shift_corners: cross cp_shift_ops, cp_shamt {
            ignore_bins ignore_other = binsof(cp_shamt.sh_other);
        }

        cp_cmp_out: coverpoint cmp_res iff (br) {
            bins not_taken = {1'b0};
            bins taken     = {1'b1};
        }

        cross_branch_outcome: cross cp_branch_op, cp_cmp_out {
            ignore_bins ignore_def = binsof(cp_branch_op.OTHER_BR);
        }
    endgroup

    alu_cg cov = new();

    // ---------------------------------------------------------
    // Golden Reference Model
    // ---------------------------------------------------------
    function automatic void golden_alu(
        input  logic [31:0] in_a,
        input  logic [31:0] in_b,
        input  logic [3:0]  in_ctrl,
        input  logic        in_br,
        output logic [31:0] exp_res,
        output logic        exp_cmp
    );
        exp_res = 32'd0;
        exp_cmp = 1'b0;

        if (in_br) begin
            case (in_ctrl)
                4'b1000: exp_cmp = (in_a == in_b);
                4'b1001: exp_cmp = (in_a != in_b);
                4'b1100: exp_cmp = ($signed(in_a) < $signed(in_b));
                4'b1101: exp_cmp = ($signed(in_a) >= $signed(in_b));
                4'b1110: exp_cmp = (in_a < in_b);
                4'b1111: exp_cmp = (in_a >= in_b);
                default: exp_cmp = 1'b0;
            endcase
        end else begin
            case (in_ctrl)
                4'b0000: exp_res = in_a + in_b;
                4'b1000: exp_res = in_a - in_b;
                4'b0100: exp_res = in_a ^ in_b;
                4'b0110: exp_res = in_a | in_b;
                4'b0111: exp_res = in_a & in_b;
                4'b0001: exp_res = in_a << in_b[4:0];
                4'b0101: exp_res = in_a >> in_b[4:0];
                4'b1101: exp_res = $signed(in_a) >>> in_b[4:0];
                4'b0010: exp_res = ($signed(in_a) < $signed(in_b)) ? 32'd1 : 32'd0;
                4'b0011: exp_res = (in_a < in_b) ? 32'd1 : 32'd0;
                default: exp_res = 32'd0;
            endcase
        end
    endfunction

    // ---------------------------------------------------------
    // Drive & Check Task
    // ---------------------------------------------------------
    task automatic apply_and_check(
        input logic        in_br,
        input logic [3:0]  in_ctrl,
        input logic [31:0] in_a,
        input logic [31:0] in_b,
        input string       tag = ""
    );
        logic [31:0] exp_res;
        logic        exp_cmp;

        branch  = in_br;
        Control = in_ctrl;
        a       = in_a;
        b       = in_b;
        #1; // Allow combinational logic to settle

        golden_alu(in_a, in_b, in_ctrl, in_br, exp_res, exp_cmp);
        test_count++;

        if ((result === exp_res) && (compare_out === exp_cmp)) begin
            pass_count++;
        end else begin
            fail_count++;
            $error("[FAIL][%s] br=%0b ctrl=%04b a=0x%08h b=0x%08h | EXP(res=0x%08h, cmp=%0b) != DUT(res=0x%08h, cmp=%0b)",
                   tag, in_br, in_ctrl, in_a, in_b, exp_res, exp_cmp, result, compare_out);
        end

        cov.sample(in_br, in_ctrl, in_a, in_b, compare_out);
        #9;
    endtask

    // ---------------------------------------------------------
    // Test Sequence
    // ---------------------------------------------------------
    initial begin
        logic [3:0] alu_ops [10] = '{
            4'b0000, // ADD
            4'b1000, // SUB
            4'b0100, // XOR
            4'b0110, // OR
            4'b0111, // AND
            4'b0001, // SLL
            4'b0101, // SRL
            4'b1101, // SRA
            4'b0010, // SLT
            4'b0011  // SLTU
        };

        logic [3:0] br_ops [6] = '{
            4'b1000, // BEQ
            4'b1001, // BNE
            4'b1100, // BLT
            4'b1101, // BGE
            4'b1110, // BLTU
            4'b1111  // BGEU
        };

        logic [31:0] corners [6] = '{
            32'h0000_0000, // 0
            32'hFFFF_FFFF, // -1 / max unsigned
            32'h7FFF_FFFF, // max signed positive
            32'h8000_0000, // min signed negative
            32'hAAAA_AAAA, // alternating 1010
            32'h5555_5555  // alternating 0101
        };

        logic [4:0] shamts [4] = '{5'd0, 5'd1, 5'd16, 5'd31};

        $display("=========================================");
        $display(" STARTING ALU UNIT VERIFICATION");
        $display("=========================================");

        // 1. Directed Corner Matrix across all 10 ALU ops (10 * 6 * 6 = 360 tests)
        foreach (alu_ops[op]) begin
            foreach (corners[i]) begin
                foreach (corners[j]) begin
                    apply_and_check(1'b0, alu_ops[op], corners[i], corners[j], "DIR_ALU_CORNER");
                end
            end
        end

        // 2. Directed Shift-Amount Sweep (0, 1, 16, 31) with upper bits masked/unmasked
        foreach (shamts[s]) begin
            // SLL, SRL, SRA with positive, negative, and MSB-set patterns
            apply_and_check(1'b0, 4'b0001, 32'h8000_0001, {27'h0, shamts[s]},        "DIR_SLL");
            apply_and_check(1'b0, 4'b0101, 32'h8000_0001, {27'h7FF_FFFF, shamts[s]}, "DIR_SRL_MASK");
            apply_and_check(1'b0, 4'b1101, 32'h8000_0000, {27'h0, shamts[s]},        "DIR_SRA_NEG");
            apply_and_check(1'b0, 4'b1101, 32'h7FFF_FFFF, {27'h555_5555, shamts[s]}, "DIR_SRA_POS");
        end

        // 3. Directed Branch Matrix across all 6 branch ops and signed/unsigned corners
        foreach (br_ops[op]) begin
            foreach (corners[i]) begin
                foreach (corners[j]) begin
                    apply_and_check(1'b1, br_ops[op], corners[i], corners[j], "DIR_BR_CORNER");
                end
            end
        end

        // 4. Invalid / Default Control Codes (branch=0 and branch=1)
        for (int c = 0; c < 16; c++) begin
            apply_and_check(1'b0, c[3:0], 32'h1234_5678, 32'h9ABC_DEF0, "DIR_ALU_ALL_CTRL");
            apply_and_check(1'b1, c[3:0], 32'h1234_5678, 32'h9ABC_DEF0, "DIR_BR_ALL_CTRL");
        end

        // 5. Constrained-Random Regression (2,000 tests)
        for (int t = 0; t < 2000; t++) begin
            logic        r_br;
            logic [3:0]  r_ctrl;
            logic [31:0] r_a, r_b;

            r_br = $urandom_range(0, 1);
            r_ctrl = r_br ? br_ops[$urandom_range(0, 5)] : alu_ops[$urandom_range(0, 9)];

            // 15% equality bias in branch mode, 10% corner bias otherwise
            if (r_br && ($urandom_range(0, 99) < 15)) begin
                r_a = $urandom();
                r_b = r_a;
            end else begin
                r_a = ($urandom_range(0, 99) < 10) ? corners[$urandom_range(0, 5)] : $urandom();
                r_b = ($urandom_range(0, 99) < 10) ? corners[$urandom_range(0, 5)] : $urandom();
            end

            apply_and_check(r_br, r_ctrl, r_a, r_b, "RAND");
        end

        $display("=========================================");
        $display(" ALU VERIFICATION COMPLETE");
        $display(" Total Checks   : %0d", test_count);
        $display(" Passed         : %0d", pass_count);
        $display(" Failed         : %0d", fail_count);
        $display(" Coverage (%%)   : %0.2f%%", cov.get_coverage());
        $display("=========================================");

        if ((fail_count == 0) && (cov.get_coverage() >= 99.9))
            $display(">>> TEST PASSED <<<");
        else
            $display(">>> TEST FAILED <<<");

        $finish;
    end

endmodule
