`timescale 1ns/1ps

// ============================================================================
// TESTBENCH : CORERV CORE-LEVEL HAZARD VERIFICATION (G4 CHECKLIST 4.13)
// Adapted for TSMC macro instr_ram.sv (rom1 / ram3)
// ============================================================================

module core_hazard_tb;

    logic clk;
    logic rst;

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // External LSU bus & IRQ ports
    logic [31:0] data_addr_o;
    logic [31:0] data_wdata_o;
    logic        data_we_o;
    logic        data_req_o;
    logic [3:0]  data_be_o;
    logic [31:0] data_rdata_i;
    logic        data_gnt_i;
    logic        data_rvalid_i;

    logic [31:0] irq_i;
    logic        irq_ack_o;
    logic [4:0]  irq_id_o;

    CoreRV #(
        .BOOT_ADDR     (32'h0000_0000),
        .INSTR_ADDR    (32'h0000_0400),
        .DATA_ADDR     (32'h0001_0000),
        .EXTERNAL_ADDR (32'h0002_0000)
    ) dut (
        .clk           (clk),
        .rst           (rst),
        .data_addr_o   (data_addr_o),
        .data_wdata_o  (data_wdata_o),
        .data_we_o     (data_we_o),
        .data_req_o    (data_req_o),
        .data_be_o     (data_be_o),
        .data_rdata_i  (data_rdata_i),
        .data_gnt_i    (data_gnt_i),
        .data_rvalid_i (data_rvalid_i),
        .irq_i         (irq_i),
        .irq_ack_o     (irq_ack_o),
        .irq_id_o      (irq_id_o)
    );

    // ------------------------------------------------------------------------
    // Behavioral Instruction Memory Feed for TSMC rom1 / ram3 in instr_ram.sv
    // ------------------------------------------------------------------------
    logic [31:0] tb_boot_mem  [0:255];
    logic [31:0] tb_instr_mem [0:255];
    logic [31:0] tb_rdata_1;
    logic [31:0] tb_rdata_2;

    always_ff @(posedge clk) begin
        if (rst) begin
            tb_rdata_1 <= 32'h0000_0013;
            tb_rdata_2 <= 32'h0000_0013;
        end else begin
            if (dut.s1.instr_mem.en_1_i)
                tb_rdata_1 <= tb_boot_mem[dut.s1.instr_mem.addr_1_i[7:0]];
            if (dut.s1.instr_mem.en_2_i)
                tb_rdata_2 <= tb_instr_mem[dut.s1.instr_mem.addr_2_i[7:0]];
        end
    end

    initial begin
        force dut.s1.instr_mem.rdata_1_o = tb_rdata_1;
        force dut.s1.instr_mem.rdata_2_o = tb_rdata_2;
    end

    // ------------------------------------------------------------------------
    // Delayed External LSU Bus Responder (multi-cycle structural stall)
    // ------------------------------------------------------------------------
    logic [31:0] ext_mem [0:255];
    int          wait_cnt;
    logic        pending_rvalid;
    logic [31:0] pending_rdata;

    always @(posedge clk) begin
        if (rst) begin
            data_gnt_i     <= 1'b0;
            data_rvalid_i  <= 1'b0;
            data_rdata_i   <= 32'd0;
            wait_cnt       <= 0;
            pending_rvalid <= 1'b0;
            pending_rdata  <= 32'd0;
        end else begin
            data_gnt_i    <= 1'b0;
            data_rvalid_i <= 1'b0;

            if (pending_rvalid) begin
                if (wait_cnt > 0) begin
                    wait_cnt <= wait_cnt - 1;
                end else begin
                    data_rvalid_i  <= 1'b1;
                    data_rdata_i   <= pending_rdata;
                    pending_rvalid <= 1'b0;
                end
            end else if (data_req_o) begin
                if (wait_cnt < 3) begin
                    wait_cnt <= wait_cnt + 1;
                end else begin
                    data_gnt_i     <= 1'b1;
                    wait_cnt       <= 2;
                    pending_rvalid <= 1'b1;
                    if (data_we_o) begin
                        if (data_be_o[0]) ext_mem[data_addr_o[9:2]][7:0]   <= data_wdata_o[7:0];
                        if (data_be_o[1]) ext_mem[data_addr_o[9:2]][15:8]  <= data_wdata_o[15:8];
                        if (data_be_o[2]) ext_mem[data_addr_o[9:2]][23:16] <= data_wdata_o[23:16];
                        if (data_be_o[3]) ext_mem[data_addr_o[9:2]][31:24] <= data_wdata_o[31:24];
                        pending_rdata <= 32'd0;
                    end else begin
                        pending_rdata <= ext_mem[data_addr_o[9:2]];
                    end
                end
            end else begin
                wait_cnt <= 0;
            end
        end
    end

    int pass_count = 0;
    int fail_count = 0;

    task automatic check_eq(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got === exp) begin
            pass_count++;
            $display("[PASS] %-38s : %0d (0x%08h)", name, got, got);
        end else begin
            fail_count++;
            $display("[FAIL] %-38s : got=0x%08h exp=0x%08h", name, got, exp);
        end
    endtask

    task automatic preload_hazard_program();
        for (int i = 0; i < 256; i++) begin
            tb_boot_mem[i]  = 32'h0000_0013;
            tb_instr_mem[i] = 32'h0000_0013;
            ext_mem[i]      = 32'h0000_0000;
        end

        tb_boot_mem[0] = 32'h4000_006F; // 0x0000: JAL x0, 0x400

        // --- 1. RAW (1-cyc, 2-cyc, 3-cyc RF bypass, Load-Use) ---
        tb_instr_mem[0]  = 32'h00A0_0093; // 0x0400: ADDI x1, x0, 10
        tb_instr_mem[1]  = 32'h0050_8113; // 0x0404: ADDI x2, x1, 5       (x2 = 15)
        tb_instr_mem[2]  = 32'h0020_81B3; // 0x0408: ADD  x3, x1, x2      (x3 = 25)
        tb_instr_mem[3]  = 32'h0030_8233; // 0x040C: ADD  x4, x1, x3      (x4 = 35)
        tb_instr_mem[4]  = 32'h0001_02B7; // 0x0410: LUI  x5, 0x10        (0x0001_0000)
        tb_instr_mem[5]  = 32'h0042_A023; // 0x0414: SW   x4, 0(x5)       (D-MEM[0] = 35)
        tb_instr_mem[6]  = 32'h0002_A303; // 0x0418: LW   x6, 0(x5)       (x6 = 35)
        tb_instr_mem[7]  = 32'h0023_03B3; // 0x041C: ADD  x7, x6, x2      (Load-Use: x7 = 50)

        // --- 2. WAW (Double write + MEM > WB forwarding priority) ---
        tb_instr_mem[8]  = 32'h00B0_0413; // 0x0420: ADDI x8, x0, 11
        tb_instr_mem[9]  = 32'h0160_0413; // 0x0424: ADDI x8, x0, 22      (x8 = 22)
        tb_instr_mem[10] = 32'h0014_0493; // 0x0428: ADDI x9, x8, 1       (x9 = 23)

        // --- 3. WAR / Self-Overwrite & x0 Guard ---
        tb_instr_mem[11] = 32'h0070_0513; // 0x042C: ADDI x10, x0, 7
        tb_instr_mem[12] = 32'h00A5_0533; // 0x0430: ADD  x10, x10, x10   (x10 = 14)
        tb_instr_mem[13] = 32'h0065_0513; // 0x0434: ADDI x10, x10, 6     (x10 = 20)
        tb_instr_mem[14] = 32'h0630_0013; // 0x0438: ADDI x0, x0, 99      (x0 = 0)
        tb_instr_mem[15] = 32'h0010_05B3; // 0x043C: ADD  x11, x0, x1     (x11 = 10)

        // --- 4. Control Hazard (2-cycle non-NOP branch shadow squash) ---
        tb_instr_mem[16] = 32'h0043_0663; // 0x0440: BEQ  x6, x4, +12     (jump to 0x044C)
        tb_instr_mem[17] = 32'h0550_0613; // 0x0444: ADDI x12, x0, 0x55   (squashed)
        tb_instr_mem[18] = 32'h0660_0693; // 0x0448: ADDI x13, x0, 0x66   (squashed)
        tb_instr_mem[19] = 32'h0770_0713; // 0x044C: ADDI x14, x0, 0x77   (x14 = 0x77)

        // --- 5. Structural Hazard (MUL stall + External LSU wait states) ---
        tb_instr_mem[20] = 32'h0220_87B3; // 0x0450: MUL  x15, x1, x2     (x15 = 150)
        tb_instr_mem[21] = 32'h0057_8813; // 0x0454: ADDI x16, x15, 5     (x16 = 155)
        tb_instr_mem[22] = 32'h0002_08B7; // 0x0458: LUI  x17, 0x20       (0x0002_0000)
        tb_instr_mem[23] = 32'h0108_A023; // 0x045C: SW   x16, 0(x17)     (ext_mem[0] = 155)
        tb_instr_mem[24] = 32'h0008_A903; // 0x0460: LW   x18, 0(x17)     (x18 = 155)
        tb_instr_mem[25] = 32'h0019_0993; // 0x0464: ADDI x19, x18, 1     (x19 = 156)
        tb_instr_mem[26] = 32'h0000_006F; // 0x0468: JAL  x0, 0           (halt loop)
    endtask

    initial begin
        $display("============================================================");
        $display("  4.13: CORERV CORE-LEVEL HAZARD VERIFICATION");
        $display("============================================================");

        rst   = 1'b1;
        irq_i = 32'h0000_0000;

        preload_hazard_program();

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        repeat (150) @(posedge clk);

        check_eq("RAW 1-cycle MEM->EX (x2 == 15)",        dut.s1.rf.regfile[2],  32'd15);
        check_eq("RAW 2-cycle WB->EX  (x3 == 25)",        dut.s1.rf.regfile[3],  32'd25);
        check_eq("RAW 3-cycle RF byp  (x4 == 35)",        dut.s1.rf.regfile[4],  32'd35);
        check_eq("RAW Load-Use LW     (x6 == 35)",        dut.s1.rf.regfile[6],  32'd35);
        check_eq("RAW Load-Use ADD    (x7 == 50)",        dut.s1.rf.regfile[7],  32'd50);

        check_eq("WAW Final Value     (x8 == 22)",        dut.s1.rf.regfile[8],  32'd22);
        check_eq("WAW MEM>WB Priority (x9 == 23)",        dut.s1.rf.regfile[9],  32'd23);

        check_eq("WAR Self-Overwrite  (x10 == 20)",       dut.s1.rf.regfile[10], 32'd20);
        check_eq("x0 Hardwired Zero   (x0 == 0)",         dut.s1.rf.regfile[0],  32'd0);
        check_eq("x0 Forwarding Guard (x11 == 10)",       dut.s1.rf.regfile[11], 32'd10);

        check_eq("Control Squash #1   (x12 == 0)",        dut.s1.rf.regfile[12], 32'd0);
        check_eq("Control Squash #2   (x13 == 0)",        dut.s1.rf.regfile[13], 32'd0);
        check_eq("Control Target      (x14 == 0x77)",     dut.s1.rf.regfile[14], 32'h77);

        check_eq("Structural MUL      (x15 == 150)",      dut.s1.rf.regfile[15], 32'd150);
        check_eq("Structural Post-MUL (x16 == 155)",      dut.s1.rf.regfile[16], 32'd155);
        check_eq("Structural Ext SW   (ext_mem[0]==155)", ext_mem[0],            32'd155);
        check_eq("Structural Ext LW   (x18 == 155)",      dut.s1.rf.regfile[18], 32'd155);
        check_eq("Structural Post-LSU (x19 == 156)",      dut.s1.rf.regfile[19], 32'd156);

        $display("============================================================");
        $display("  4.13 SUMMARY : Passed = %0d | Failed = %0d", pass_count, fail_count);
        $display("============================================================");
        if (fail_count == 0)
            $display("STATUS: PASS");
        else
            $display("STATUS: FAIL");
        $finish;
    end

endmodule
