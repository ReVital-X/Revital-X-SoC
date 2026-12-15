`timescale 1ns/1ps

// ============================================================================
// TESTBENCH : STALL_CONTROLLER (HAZARD & FORWARDING UNIT)
// ============================================================================
// Matches stall_controller.sv exact interface & sequential M_busy behavior.
// Covers G4 Checklist Item 4.8:
//   1. rs1, rs2, and both-operand hazards (ForwardAE / ForwardBE)
//   2. ALU-to-use (1-cycle MEM 2'b10, 2-cycle WB 2'b01, MEM > WB priority)
//   3. LOAD-to-use (rs1D, rs2D, both operands, uses_rs* & rdE==0 guards)
//   4. STORE-to-use (Load->Store base/data hazard + Store EX forwarding)
//   5. Multi-cycle stalls (lsu_busy, mul_req -> mul_start -> M_busy -> M_over)
//   6. Reset suppression (ForwardAE/BE, mul_start, M_busy clear) & x0 guard
//   7. 1,000 constrained-random cycles + functional covergroup (hazard_cg)
// ============================================================================

module stall_controller_tb;

    // ------------------------------------------------------------------------
    // Clock & Reset
    // ------------------------------------------------------------------------
    logic clk;
    logic rst;

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ------------------------------------------------------------------------
    // DUT Signals
    // ------------------------------------------------------------------------
    logic [4:0] rs1E, rs2E, rdW, rdM;
    logic       RegWriteW, RegWriteM;
    logic [1:0] ForwardAE, ForwardBE;

    logic [4:0] rs1D, rs2D, rdE;
    logic       uses_rs1D, uses_rs2D, loadE;
    logic       load_hazard;

    logic       mul_req;
    logic       M_over;
    logic       mul_start;

    logic       lsu_busy;
    logic       pipe_stall;

    // ------------------------------------------------------------------------
    // DUT Instantiation
    // ------------------------------------------------------------------------
    stall_controller dut (
        .clk         (clk),
        .rst         (rst),
        .rs1E        (rs1E),
        .rs2E        (rs2E),
        .rdW         (rdW),
        .rdM         (rdM),
        .RegWriteW   (RegWriteW),
        .RegWriteM   (RegWriteM),
        .ForwardAE   (ForwardAE),
        .ForwardBE   (ForwardBE),
        .rs1D        (rs1D),
        .rs2D        (rs2D),
        .rdE         (rdE),
        .uses_rs1D   (uses_rs1D),
        .uses_rs2D   (uses_rs2D),
        .loadE       (loadE),
        .load_hazard (load_hazard),
        .mul_req     (mul_req),
        .M_over      (M_over),
        .mul_start   (mul_start),
        .lsu_busy    (lsu_busy),
        .pipe_stall  (pipe_stall)
    );

    // ------------------------------------------------------------------------
    // Golden Reference State & Counters
    // ------------------------------------------------------------------------
    logic exp_M_busy;

    int total_checks = 0;
    int pass_count   = 0;
    int fail_count   = 0;

    // ------------------------------------------------------------------------
    // Functional Coverage
    // ------------------------------------------------------------------------
    covergroup hazard_cg;
        cp_rst: coverpoint rst {
            bins inactive = {1'b0};
            bins active   = {1'b1};
        }

        cp_fwdA: coverpoint ForwardAE {
            bins rf_none = {2'b00};
            bins wb_fwd  = {2'b01};
            bins mem_fwd = {2'b10};
        }

        cp_fwdB: coverpoint ForwardBE {
            bins rf_none = {2'b00};
            bins wb_fwd  = {2'b01};
            bins mem_fwd = {2'b10};
        }

        cx_fwd_both: cross cp_fwdA, cp_fwdB;

        cp_load_haz: coverpoint load_hazard {
            bins no_haz = {1'b0};
            bins haz    = {1'b1};
        }

        cp_load_src: coverpoint {loadE, (rdE != 5'd0),
                                 (uses_rs1D && (rs1D == rdE)),
                                 (uses_rs2D && (rs2D == rdE))} {
            bins no_load       = {4'b0???};
            bins load_x0       = {4'b10??};
            bins load_rs1_only = {4'b1110};
            bins load_rs2_only = {4'b1101};
            bins load_both_ops = {4'b1111};
            bins load_no_match = {4'b1100};
        }

        cp_mul_start: coverpoint mul_start {
            bins idle  = {1'b0};
            bins start = {1'b1};
        }

        cp_stall_src: coverpoint {lsu_busy, mul_start, (exp_M_busy && !M_over)} {
            bins idle             = {3'b000};
            bins lsu_only         = {3'b100};
            bins mul_launch       = {3'b010};
            bins mul_wait         = {3'b001};
            bins lsu_and_mul_wait = {3'b101};
        }

        cp_pipe_stall: coverpoint pipe_stall {
            bins clear  = {1'b0};
            bins active = {1'b1};
        }
    endgroup

    hazard_cg cg = new();

    // ------------------------------------------------------------------------
    // Task: Set All Inputs to Idle
    // ------------------------------------------------------------------------
    task automatic set_idle_inputs();
        rst       = 1'b0;
        rs1E      = 5'd0;
        rs2E      = 5'd0;
        rdW       = 5'd0;
        rdM       = 5'd0;
        RegWriteW = 1'b0;
        RegWriteM = 1'b0;
        rs1D      = 5'd0;
        rs2D      = 5'd0;
        rdE       = 5'd0;
        uses_rs1D = 1'b0;
        uses_rs2D = 1'b0;
        loadE     = 1'b0;
        mul_req   = 1'b0;
        M_over    = 1'b0;
        lsu_busy  = 1'b0;
    endtask

    // ------------------------------------------------------------------------
    // Task: Step One Clock Cycle & Compare Against Golden Model
    // (Call after driving inputs; checks pre-edge comb outputs, then steps clk)
    // ------------------------------------------------------------------------
    task automatic step_and_check(input string tag);
        logic [1:0] exp_fwdA, exp_fwdB;
        logic       exp_load_haz;
        logic       exp_mul_start;
        logic       exp_pipe_stall;
        logic       next_M_busy;

        #1; // Wait for combinational settle before posedge clk

        // 1. Golden Forwarding
        exp_fwdA = 2'b00;
        exp_fwdB = 2'b00;
        if (!rst) begin
            if ((rs1E == rdM) && RegWriteM && (rdM != 5'd0))
                exp_fwdA = 2'b10;
            else if ((rs1E == rdW) && RegWriteW && (rdW != 5'd0))
                exp_fwdA = 2'b01;

            if ((rs2E == rdM) && RegWriteM && (rdM != 5'd0))
                exp_fwdB = 2'b10;
            else if ((rs2E == rdW) && RegWriteW && (rdW != 5'd0))
                exp_fwdB = 2'b01;
        end

        // 2. Golden Load-Use Hazard
        exp_load_haz = loadE && (rdE != 5'd0) &&
                       ((uses_rs1D && (rs1D == rdE)) ||
                        (uses_rs2D && (rs2D == rdE)));

        // 3. Golden Multiplier Start & Pipeline Stall
        exp_mul_start  = mul_req && !exp_M_busy && !M_over && !lsu_busy && !rst;
        exp_pipe_stall = lsu_busy || exp_mul_start || (exp_M_busy && !M_over);

        // 4. Compare
        total_checks++;
        cg.sample();

        if (ForwardAE   === exp_fwdA      &&
            ForwardBE   === exp_fwdB      &&
            load_hazard === exp_load_haz  &&
            mul_start   === exp_mul_start &&
            pipe_stall  === exp_pipe_stall) begin
            pass_count++;
        end else begin
            fail_count++;
            $display("[FAIL] %s @ %0t (exp_M_busy=%b)", tag, $time, exp_M_busy);
            $display("  Got : FwdA=%b FwdB=%b load_haz=%b mul_start=%b pipe_stall=%b",
                     ForwardAE, ForwardBE, load_hazard, mul_start, pipe_stall);
            $display("  Exp : FwdA=%b FwdB=%b load_haz=%b mul_start=%b pipe_stall=%b",
                     exp_fwdA, exp_fwdB, exp_load_haz, exp_mul_start, exp_pipe_stall);
        end

        // 5. Compute Next Golden M_busy & Advance Clock
        if (rst)
            next_M_busy = 1'b0;
        else if (M_over)
            next_M_busy = 1'b0;
        else if (exp_mul_start)
            next_M_busy = 1'b1;
        else
            next_M_busy = exp_M_busy;

        @(posedge clk);
        exp_M_busy = next_M_busy;
        @(negedge clk);
    endtask

    // ------------------------------------------------------------------------
    // Main Stimulus Sequence
    // ------------------------------------------------------------------------
    initial begin
        $display("============================================================");
        $display("  STARTING STALL_CONTROLLER (HAZARD UNIT) VERIFICATION");
        $display("============================================================");

        exp_M_busy = 1'b0;
        set_idle_inputs();
        rst = 1'b1;
        @(negedge clk);

        // 0. Reset Behavior (forwarding & mul_start suppressed under rst)
        rs1E = 5'd5; rs2E = 5'd6; rdM = 5'd5; RegWriteM = 1'b1;
        rdW  = 5'd6; RegWriteW = 1'b1; mul_req = 1'b1;
        step_and_check("Reset suppresses forwarding & mul_start");

        set_idle_inputs();
        step_and_check("Post-reset idle");

        // 1. ALU-to-use: rs1, rs2, and both operands (1-cycle MEM fwd)
        set_idle_inputs();
        rs1E = 5'd5; rs2E = 5'd6; rdM = 5'd5; RegWriteM = 1'b1;
        step_and_check("ALU-to-use rs1 MEM fwd");

        set_idle_inputs();
        rs1E = 5'd5; rs2E = 5'd6; rdM = 5'd6; RegWriteM = 1'b1;
        step_and_check("ALU-to-use rs2 MEM fwd");

        set_idle_inputs();
        rs1E = 5'd5; rs2E = 5'd5; rdM = 5'd5; RegWriteM = 1'b1;
        step_and_check("ALU-to-use both operands MEM fwd");

        // 2. ALU-to-use: 2-cycle WB fwd & MEM > WB priority
        set_idle_inputs();
        rs1E = 5'd7; rs2E = 5'd8; rdW = 5'd7; RegWriteW = 1'b1;
        step_and_check("ALU-to-use rs1 WB fwd");

        set_idle_inputs();
        rs1E = 5'd7; rs2E = 5'd8; rdW = 5'd8; RegWriteW = 1'b1;
        step_and_check("ALU-to-use rs2 WB fwd");

        set_idle_inputs();
        rs1E = 5'd9; rs2E = 5'd9;
        rdM  = 5'd9; RegWriteM = 1'b1;
        rdW  = 5'd9; RegWriteW = 1'b1;
        step_and_check("ALU-to-use MEM over WB priority (both ops)");

        set_idle_inputs();
        rs1E = 5'd9;  rs2E = 5'd10;
        rdM  = 5'd9;  RegWriteM = 1'b1;
        rdW  = 5'd10; RegWriteW = 1'b1;
        step_and_check("ALU-to-use cross MEM(rs1) + WB(rs2)");

        set_idle_inputs();
        rs1E = 5'd10; rs2E = 5'd9;
        rdM  = 5'd9;  RegWriteM = 1'b1;
        rdW  = 5'd10; RegWriteW = 1'b1;
        step_and_check("ALU-to-use cross WB(rs1) + MEM(rs2)");

        // 3. x0 Zero-Register Guard
        set_idle_inputs();
        rs1E = 5'd0; rs2E = 5'd0; rdM = 5'd0; RegWriteM = 1'b1; rdW = 5'd0; RegWriteW = 1'b1;
        step_and_check("x0 forwarding guard");

        set_idle_inputs();
        loadE = 1'b1; rdE = 5'd0; rs1D = 5'd0; rs2D = 5'd0; uses_rs1D = 1'b1; uses_rs2D = 1'b1;
        step_and_check("x0 load-use guard");

        // 4. LOAD-to-use Sequences
        set_idle_inputs();
        loadE = 1'b1; rdE = 5'd12; rs1D = 5'd12; rs2D = 5'd3; uses_rs1D = 1'b1; uses_rs2D = 1'b1;
        step_and_check("LOAD-to-use rs1 hazard");

        set_idle_inputs();
        loadE = 1'b1; rdE = 5'd12; rs1D = 5'd3; rs2D = 5'd12; uses_rs1D = 1'b1; uses_rs2D = 1'b1;
        step_and_check("LOAD-to-use rs2 hazard");

        set_idle_inputs();
        loadE = 1'b1; rdE = 5'd12; rs1D = 5'd12; rs2D = 5'd12; uses_rs1D = 1'b1; uses_rs2D = 1'b1;
        step_and_check("LOAD-to-use both operands hazard");

        set_idle_inputs();
        loadE = 1'b1; rdE = 5'd12; rs1D = 5'd12; rs2D = 5'd12; uses_rs1D = 1'b0; uses_rs2D = 1'b0;
        step_and_check("LOAD-to-use suppressed when uses_rs1D/2D=0");

        // 5. STORE-to-use Sequences
        set_idle_inputs();
        loadE = 1'b1; rdE = 5'd14; rs1D = 5'd14; rs2D = 5'd2; uses_rs1D = 1'b1; uses_rs2D = 1'b1;
        step_and_check("STORE-to-use Load->Store base addr rs1");

        set_idle_inputs();
        loadE = 1'b1; rdE = 5'd15; rs1D = 5'd2; rs2D = 5'd15; uses_rs1D = 1'b1; uses_rs2D = 1'b1;
        step_and_check("STORE-to-use Load->Store data rs2");

        set_idle_inputs();
        rs1E = 5'd14; rs2E = 5'd15; rdM = 5'd14; RegWriteM = 1'b1; rdW = 5'd15; RegWriteW = 1'b1;
        step_and_check("STORE-to-use EX fwd base(MEM) & data(WB)");

        // 6. LSU Stall & Multiplier Lifecycle (mul_req -> mul_start -> M_busy -> M_over)
        set_idle_inputs();
        lsu_busy = 1'b1; mul_req = 1'b1;
        step_and_check("LSU busy blocks mul_start & stalls pipe");

        set_idle_inputs();
        mul_req = 1'b1;
        step_and_check("MUL cycle 0: mul_start=1, pipe_stall=1");

        set_idle_inputs();
        mul_req = 1'b1; // M_busy is now 1 -> mul_start must drop to 0, pipe_stall stays 1
        step_and_check("MUL cycle 1: M_busy=1 wait state");

        set_idle_inputs();
        mul_req = 1'b1; lsu_busy = 1'b1; // Concurrent lsu_busy + M_busy
        step_and_check("MUL cycle 2: M_busy=1 + lsu_busy=1");

        set_idle_inputs();
        mul_req = 1'b1; M_over = 1'b1; // Completion cycle: pipe_stall drops to 0, M_busy clears
        step_and_check("MUL cycle 3: M_over=1 releases pipe_stall");

        set_idle_inputs();
        step_and_check("MUL post-completion idle (M_busy=0)");

        // Mid-flight reset clears M_busy
        set_idle_inputs();
        mul_req = 1'b1;
        step_and_check("MUL start before mid-flight reset");

        set_idle_inputs();
        rst = 1'b1;
        step_and_check("Mid-flight reset clears M_busy");

        // 7. Constrained-Random Regression (1,000 cycles)
        for (int i = 0; i < 1000; i++) begin
            rst       = ($urandom_range(0, 49) == 0);
            rs1E      = $urandom_range(0, 31);
            rs2E      = $urandom_range(0, 31);
            rdM       = $urandom_range(0, 31);
            rdW       = $urandom_range(0, 31);
            RegWriteM = $urandom_range(0, 1);
            RegWriteW = $urandom_range(0, 1);
            rs1D      = $urandom_range(0, 31);
            rs2D      = $urandom_range(0, 31);
            rdE       = $urandom_range(0, 31);
            uses_rs1D = $urandom_range(0, 1);
            uses_rs2D = $urandom_range(0, 1);
            loadE     = $urandom_range(0, 1);
            lsu_busy  = ($urandom_range(0, 7) == 0);
            mul_req   = ($urandom_range(0, 5) == 0);
            M_over    = exp_M_busy ? ($urandom_range(0, 2) == 0) : ($urandom_range(0, 15) == 0);
            step_and_check($sformatf("RAND_%0d", i));
        end

        $display("============================================================");
        $display("  STALL_CONTROLLER TESTBENCH SUMMARY");
        $display("  Total Checks : %0d", total_checks);
        $display("  Passed       : %0d", pass_count);
        $display("  Failed       : %0d", fail_count);
        $display("  Coverage     : %0.2f%%", cg.get_coverage());
        $display("============================================================");

        if (fail_count == 0)
            $display("STATUS: PASS");
        else
            $display("STATUS: FAIL");

        $finish;
    end

endmodule
