`timescale 1ns/1ps

// ============================================================================
// TESTBENCH : CORERV RESET & INTERRUPT ENTRY (G4 CHECKLIST 4.12)
// Adapted for TSMC macro instr_ram.sv (rom1 / ram3)
// ============================================================================

module core_reset_irq_tb;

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
    // Scoreboard & Trap Monitors
    // ------------------------------------------------------------------------
    int pass_count = 0;
    int fail_count = 0;
    int trace_cyc  = 0;

    logic        first_fetch_checked = 1'b0;
    logic [31:0] first_pc            = 32'hFFFF_FFFF;
    logic        saw_mtvec_jump      = 1'b0;
    logic        saw_irq_ack         = 1'b0;
    logic [4:0]  captured_irq_id     = 5'd0;

    task automatic check_eq(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got === exp) begin
            pass_count++;
            $display("[PASS] %-34s : 0x%08h", name, got);
        end else begin
            fail_count++;
            $display("[FAIL] %-34s : got=0x%08h exp=0x%08h", name, got, exp);
        end
    endtask

    task automatic preload_program();
        for (int i = 0; i < 256; i++) begin
            tb_boot_mem[i]  = 32'h0000_0013; // NOP
            tb_instr_mem[i] = 32'h0000_0013; // NOP
        end

        // Boot vector @ 0x0000_0000 -> jump to 0x0000_0400
        tb_boot_mem[0] = 32'h4000_006F; // JAL x0, 0x400

        // Main program @ 0x0000_0400: enable mtvec=0x500, mie=-1, mstatus.MIE=1
        tb_instr_mem[0]  = 32'h5000_0413; // 0x0400: ADDI   x8, x0, 0x500
        tb_instr_mem[1]  = 32'h3054_1073; // 0x0404: CSRRW  x0, mtvec, x8
        tb_instr_mem[2]  = 32'hFFF0_0493; // 0x0408: ADDI   x9, x0, -1
        tb_instr_mem[3]  = 32'h3044_9073; // 0x040C: CSRRW  x0, mie, x9
        tb_instr_mem[4]  = 32'h3004_6073; // 0x0410: CSRRSI x0, mstatus, 8 (MIE=1)

        // Traceable instruction stream (IRQ asserted mid-stream)
        tb_instr_mem[5]  = 32'h0010_0093; // 0x0414: ADDI x1, x0, 1
        tb_instr_mem[6]  = 32'h0020_0113; // 0x0418: ADDI x2, x0, 2
        tb_instr_mem[7]  = 32'h0030_0193; // 0x041C: ADDI x3, x0, 3
        tb_instr_mem[8]  = 32'h0040_0213; // 0x0420: ADDI x4, x0, 4
        tb_instr_mem[9]  = 32'h0050_0293; // 0x0424: ADDI x5, x0, 5
        tb_instr_mem[10] = 32'h0550_0A93; // 0x0428: ADDI x21, x0, 0x55 (post-IRQ marker)
        tb_instr_mem[11] = 32'h0000_006F; // 0x042C: JAL  x0, 0         (halt loop)

        // ISR @ 0x0000_0500 (index 64 = (0x500 - 0x400)/4)
        tb_instr_mem[64] = 32'h0AA0_0A13; // 0x0500: ADDI  x20, x0, 0xAA (ISR marker)
        tb_instr_mem[65] = 32'h3410_2B73; // 0x0504: CSRRS x22, mepc, x0
        tb_instr_mem[66] = 32'h3420_2BF3; // 0x0508: CSRRS x23, mcause, x0
        tb_instr_mem[67] = 32'h3020_0073; // 0x050C: MRET
    endtask

    // Monitor Reset PC, first 12 active cycles, mtvec entry, and IRQ ack
    always @(posedge clk) begin
        if (!rst) begin
            if (!first_fetch_checked) begin
                first_pc            <= dut.s1.PC;
                first_fetch_checked <= 1'b1;
            end
            if (trace_cyc < 12) begin
                $display("[CYC %02d] PC=%08h boot=%b en1=%b a1=%0d r1=%08h rdata_a=%08h",
                         trace_cyc, dut.s1.PC, dut.s1.instr_mem.boot_mode,
                         dut.s1.instr_mem.en_1_i, dut.s1.instr_mem.addr_1_i,
                         dut.s1.instr_mem.rdata_1_o, dut.s1.instr_mem.rdata_a_o);
                trace_cyc <= trace_cyc + 1;
            end
            if (dut.s1.PC === 32'h0000_0500)
                saw_mtvec_jump <= 1'b1;
            if (irq_ack_o) begin
                saw_irq_ack     <= 1'b1;
                captured_irq_id <= irq_id_o;
            end
        end
    end

    initial begin
        $display("============================================================");
        $display("  4.12: CORERV RESET & INTERRUPT ENTRY VERIFICATION");
        $display("============================================================");

        rst           = 1'b1;
        irq_i         = 32'h0000_0000;
        data_gnt_i    = 1'b0;
        data_rvalid_i = 1'b0;
        data_rdata_i  = 32'h0000_0000;

        preload_program();

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        fork
            begin
                wait (dut.s1.PC === 32'h0000_0418);
                @(posedge clk);
                irq_i = 32'h0000_0800; // bit 11 = Machine External Interrupt
                repeat (4) @(posedge clk);
                irq_i = 32'h0000_0000;
            end
            begin
                repeat (150) @(posedge clk);
                $display("[TIMEOUT] Core did not reach 0x0418 IRQ window.");
                fail_count++;
            end
        join_any
        disable fork;

        repeat (60) @(posedge clk);

        check_eq("Reset PC == BOOT_ADDR",       first_pc,                          32'h0000_0000);
        check_eq("IRQ Acknowledge Pulsed",      {31'd0, saw_irq_ack},              32'd1);
        check_eq("PC Jumped to mtvec (0x500)",  {31'd0, saw_mtvec_jump},           32'd1);
        check_eq("ISR Marker (x20 == 0xAA)",    dut.s1.rf.regfile[20],             32'h0000_00AA);
        check_eq("mcause Interrupt MSB == 1",   {31'd0, dut.s1.rf.regfile[23][31]},32'd1);

        if ((dut.s1.rf.regfile[22][1:0] == 2'b00) &&
            (dut.s1.rf.regfile[22] >= 32'h0000_0414) &&
            (dut.s1.rf.regfile[22] <= 32'h0000_042C)) begin
            pass_count++;
            $display("[PASS] %-34s : 0x%08h", "mepc Clean Boundary Save (x22)", dut.s1.rf.regfile[22]);
        end else begin
            fail_count++;
            $display("[FAIL] %-34s : mepc=0x%08h (expected aligned 0x0414..0x042C)",
                     "mepc Clean Boundary Save (x22)", dut.s1.rf.regfile[22]);
        end

        check_eq("Stream x1 == 1",              dut.s1.rf.regfile[1],              32'd1);
        check_eq("Stream x2 == 2",              dut.s1.rf.regfile[2],              32'd2);
        check_eq("Stream x3 == 3",              dut.s1.rf.regfile[3],              32'd3);
        check_eq("Stream x4 == 4",              dut.s1.rf.regfile[4],              32'd4);
        check_eq("Stream x5 == 5",              dut.s1.rf.regfile[5],              32'd5);
        check_eq("Post-MRET Marker (x21==0x55)",dut.s1.rf.regfile[21],             32'h0000_0055);

        $display("============================================================");
        $display("  4.12 SUMMARY : Passed = %0d | Failed = %0d | irq_id = %0d",
                 pass_count, fail_count, captured_irq_id);
        $display("============================================================");
        if (fail_count == 0)
            $display("STATUS: PASS");
        else
            $display("STATUS: FAIL");
        $finish;
    end

endmodule
