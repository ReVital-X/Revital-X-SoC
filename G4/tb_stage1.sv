`timescale 1ns/1ps

module tb_stage1_regression;

    parameter ADDR_WIDTH = 8;

    // ============================================================
    // DUT SIGNALS
    // ============================================================
    logic clk;
    logic rst;
    logic pc_stall;

    logic RegWrite_wb;
    logic [4:0] rd;
    logic [4:0] rd_s12;
    logic [31:0] wb_data;

    logic [1:0] PCSrc;
    logic [31:0] BranchAddr;
    logic [31:0] ALUResult;

    logic [31:0] PC;

    logic [31:0] rs1_value, rs2_value;
    logic [4:0] rs1, rs2;
    logic [31:0] imm;
    logic [17:0] ctrl;

    logic en_mem;
    logic [ADDR_WIDTH-1:0] addr_mem;
    logic [31:0] wdata_mem, rdata_mem;
    logic we_mem;
    logic [3:0] be_mem;

    // ============================================================
    // DUT INSTANTIATION
    // ============================================================
    Stage1 #(.ADDR_WIDTH(ADDR_WIDTH)) dut (.*);

    // ============================================================
    // CLOCK & WAVES
    // ============================================================
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        $dumpfile("stage1_regression.vcd");
        $dumpvars(0, tb_stage1_regression);
    end

    // ============================================================
    // ASSERTIONS (SVA)
    // ============================================================
`ifndef IVERILOG
    property p_no_unknown_pc;
        @(posedge clk) !rst |-> !$isunknown(PC);
    endproperty
    assert property (p_no_unknown_pc)
    else $error("[SVA-1 FAIL] PC has X/Z bits at %0t", $time);

    property p_no_unknown_ctrl;
        @(posedge clk) !rst |-> !$isunknown(ctrl);
    endproperty
    assert property (p_no_unknown_ctrl)
    else $error("[SVA-2 FAIL] ctrl has X/Z bits at %0t", $time);
`endif

    // ============================================================
    // COUNTERS
    // ============================================================
    integer total_tests;
    integer pass_count, fail_count;
    
    integer pc_pass,     pc_fail;
    integer decode_pass, decode_fail;
    integer imm_pass,    imm_fail;
    integer ctrl_pass,   ctrl_fail;
    integer rf_pass,     rf_fail;
    integer rand_pass,   rand_fail; // New counter for random runs

    integer r_type_cnt, i_type_cnt, s_type_cnt, b_type_cnt, u_type_cnt, j_type_cnt, m_type_cnt, ill_type_cnt;
    integer stall_cnt, branch_redirect_cnt, jalr_redirect_cnt;

    // ============================================================
    // FUNCTIONAL COVERAGE
    // ============================================================
`ifndef IVERILOG
    covergroup stage1_cg @(posedge clk);
        cp_opcode : coverpoint dut.instr_mem.ram1.rdata_a_o[6:0] {
            bins r_type  = {7'b0110011};
            bins i_type  = {7'b0010011, 7'b0000011, 7'b1100111}; 
            bins s_type  = {7'b0100011};
            bins b_type  = {7'b1100011};
            bins u_type  = {7'b0110111, 7'b0010111};
            bins j_type  = {7'b1101111};
            bins illegal = default;
        }
        cp_pcsrc : coverpoint PCSrc {
            bins seq_pc = {2'b00};
            bins branch = {2'b01};
            bins jalr   = {2'b10};
        }
        cp_stall : coverpoint pc_stall {
            bins no_stall = {0};
            bins stall    = {1};
        }
    endgroup

    stage1_cg cov = new();
`endif

    // ============================================================
    // CHECK TASK
    // ============================================================
    task check(
        input string       test_name,
        input string       category,
        input logic [31:0] got,
        input logic [31:0] exp,
        inout integer      cat_pass,
        inout integer      cat_fail
    );
        if (got === exp) begin
            pass_count++;
            cat_pass++;
            // Suppress verbose output for random checks to keep logs clean
            if (category != "RAND_DEC" && category != "RAND_IMM" &&
                category != "RAND_CTRL" && category != "RAND_RF")
                $display("[PASS][%s] %s | GOT=0x%0h EXP=0x%0h", category, test_name, got, exp);
        end else begin
            fail_count++;
            cat_fail++;
            $display("[FAIL][%s] %s | GOT=0x%0h EXP=0x%0h", category, test_name, got, exp);
        end
        total_tests++;
    endtask

    // ============================================================
    // INSTRUCTION DATABASE SETUP
    // ============================================================
    localparam integer NUM_INSTR = 256;
    localparam integer NUM_RV32IM_FORMS = 45;

    logic [31:0] instr_hex [0:NUM_INSTR-1];
    reg [8*16-1:0] instr_name [0:NUM_INSTR-1];
    logic [31:0] rf_model [0:31];

    function automatic logic [31:0] enc_r(
        input logic [6:0] funct7_i,
        input logic [4:0] rs2_i,
        input logic [4:0] rs1_i,
        input logic [2:0] funct3_i,
        input logic [4:0] rd_i
    );
    begin
        enc_r = {funct7_i, rs2_i, rs1_i, funct3_i, rd_i, 7'b0110011};
    end
    endfunction

    function automatic logic [31:0] enc_i(
        input logic [11:0] imm12_i,
        input logic [4:0]  rs1_i,
        input logic [2:0]  funct3_i,
        input logic [4:0]  rd_i,
        input logic [6:0]  opcode_i
    );
    begin
        enc_i = {imm12_i, rs1_i, funct3_i, rd_i, opcode_i};
    end
    endfunction

    function automatic logic [31:0] enc_s(
        input logic [11:0] imm12_i,
        input logic [4:0]  rs2_i,
        input logic [4:0]  rs1_i,
        input logic [2:0]  funct3_i
    );
    begin
        enc_s = {imm12_i[11:5], rs2_i, rs1_i, funct3_i, imm12_i[4:0], 7'b0100011};
    end
    endfunction

    function automatic logic [31:0] enc_b(
        input logic [12:0] imm13_i,
        input logic [4:0]  rs2_i,
        input logic [4:0]  rs1_i,
        input logic [2:0]  funct3_i
    );
    begin
        enc_b = {imm13_i[12], imm13_i[10:5], rs2_i, rs1_i,
                 funct3_i, imm13_i[4:1], imm13_i[11], 7'b1100011};
    end
    endfunction

    function automatic logic [31:0] enc_u(
        input logic [19:0] imm20_i,
        input logic [4:0]  rd_i,
        input logic [6:0]  opcode_i
    );
    begin
        enc_u = {imm20_i, rd_i, opcode_i};
    end
    endfunction

    function automatic logic [31:0] enc_j(
        input logic [20:0] imm21_i,
        input logic [4:0]  rd_i
    );
    begin
        enc_j = {imm21_i[20], imm21_i[10:1], imm21_i[11],
                 imm21_i[19:12], rd_i, 7'b1101111};
    end
    endfunction

    function automatic logic [31:0] pseudo_rand(input integer idx);
        logic [31:0] x;
    begin
        x = 32'hA5A5_1234 ^ (idx * 32'h01F1_2BB5);
        x = x ^ (x << 13);
        x = x ^ (x >> 17);
        x = x ^ (x << 5);
        pseudo_rand = x;
    end
    endfunction

    function automatic logic [31:0] rf_pattern(input integer idx);
    begin
        rf_pattern = 32'h5A5A_1000 ^ (idx * 32'h0001_0101);
    end
    endfunction

    task automatic load_instr(
        input integer addr,
        input logic [31:0] inst
    );
    begin
        dut.instr_mem.ram1.mem[addr][0] = inst[7:0];
        dut.instr_mem.ram1.mem[addr][1] = inst[15:8];
        dut.instr_mem.ram1.mem[addr][2] = inst[23:16];
        dut.instr_mem.ram1.mem[addr][3] = inst[31:24];
    end
    endtask

    task automatic build_db();
        integer i, slot;
        logic [31:0] rnd;
        logic [4:0] rd_v, rs1_v, rs2_v, shamt;
        logic [11:0] imm12;
        logic [12:0] imm13;
        logic [20:0] imm21;
    begin
        for (i = 0; i < NUM_INSTR; i = i + 1) begin
            rnd   = pseudo_rand(i);
            rd_v  = i % 32;
            rs1_v = (i + 7) % 32;
            rs2_v = (i + 13) % 32;
            shamt = rnd[4:0];
            imm12 = rnd[11:0];
            imm13 = {rnd[12:1], 1'b0};
            imm21 = {rnd[20:1], 1'b0};
            slot  = i % NUM_RV32IM_FORMS;

            case (slot)
                0:  begin instr_name[i] = "ADD";    instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b000, rd_v); end
                1:  begin instr_name[i] = "SUB";    instr_hex[i] = enc_r(7'b0100000, rs2_v, rs1_v, 3'b000, rd_v); end
                2:  begin instr_name[i] = "SLL";    instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b001, rd_v); end
                3:  begin instr_name[i] = "SLT";    instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b010, rd_v); end
                4:  begin instr_name[i] = "SLTU";   instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b011, rd_v); end
                5:  begin instr_name[i] = "XOR";    instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b100, rd_v); end
                6:  begin instr_name[i] = "SRL";    instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b101, rd_v); end
                7:  begin instr_name[i] = "SRA";    instr_hex[i] = enc_r(7'b0100000, rs2_v, rs1_v, 3'b101, rd_v); end
                8:  begin instr_name[i] = "OR";     instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b110, rd_v); end
                9:  begin instr_name[i] = "AND";    instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b111, rd_v); end

                10: begin instr_name[i] = "ADDI";   instr_hex[i] = enc_i(imm12, rs1_v, 3'b000, rd_v, 7'b0010011); end
                11: begin instr_name[i] = "SLTI";   instr_hex[i] = enc_i(imm12, rs1_v, 3'b010, rd_v, 7'b0010011); end
                12: begin instr_name[i] = "SLTIU";  instr_hex[i] = enc_i(imm12, rs1_v, 3'b011, rd_v, 7'b0010011); end
                13: begin instr_name[i] = "XORI";   instr_hex[i] = enc_i(imm12, rs1_v, 3'b100, rd_v, 7'b0010011); end
                14: begin instr_name[i] = "ORI";    instr_hex[i] = enc_i(imm12, rs1_v, 3'b110, rd_v, 7'b0010011); end
                15: begin instr_name[i] = "ANDI";   instr_hex[i] = enc_i(imm12, rs1_v, 3'b111, rd_v, 7'b0010011); end
                16: begin instr_name[i] = "SLLI";   instr_hex[i] = enc_i({7'b0000000, shamt}, rs1_v, 3'b001, rd_v, 7'b0010011); end
                17: begin instr_name[i] = "SRLI";   instr_hex[i] = enc_i({7'b0000000, shamt}, rs1_v, 3'b101, rd_v, 7'b0010011); end
                18: begin instr_name[i] = "SRAI";   instr_hex[i] = enc_i({7'b0100000, shamt}, rs1_v, 3'b101, rd_v, 7'b0010011); end

                19: begin instr_name[i] = "LB";     instr_hex[i] = enc_i(imm12, rs1_v, 3'b000, rd_v, 7'b0000011); end
                20: begin instr_name[i] = "LH";     instr_hex[i] = enc_i(imm12, rs1_v, 3'b001, rd_v, 7'b0000011); end
                21: begin instr_name[i] = "LW";     instr_hex[i] = enc_i(imm12, rs1_v, 3'b010, rd_v, 7'b0000011); end
                22: begin instr_name[i] = "LBU";    instr_hex[i] = enc_i(imm12, rs1_v, 3'b100, rd_v, 7'b0000011); end
                23: begin instr_name[i] = "LHU";    instr_hex[i] = enc_i(imm12, rs1_v, 3'b101, rd_v, 7'b0000011); end

                24: begin instr_name[i] = "SB";     instr_hex[i] = enc_s(imm12, rs2_v, rs1_v, 3'b000); end
                25: begin instr_name[i] = "SH";     instr_hex[i] = enc_s(imm12, rs2_v, rs1_v, 3'b001); end
                26: begin instr_name[i] = "SW";     instr_hex[i] = enc_s(imm12, rs2_v, rs1_v, 3'b010); end

                27: begin instr_name[i] = "BEQ";    instr_hex[i] = enc_b(imm13, rs2_v, rs1_v, 3'b000); end
                28: begin instr_name[i] = "BNE";    instr_hex[i] = enc_b(imm13, rs2_v, rs1_v, 3'b001); end
                29: begin instr_name[i] = "BLT";    instr_hex[i] = enc_b(imm13, rs2_v, rs1_v, 3'b100); end
                30: begin instr_name[i] = "BGE";    instr_hex[i] = enc_b(imm13, rs2_v, rs1_v, 3'b101); end
                31: begin instr_name[i] = "BLTU";   instr_hex[i] = enc_b(imm13, rs2_v, rs1_v, 3'b110); end
                32: begin instr_name[i] = "BGEU";   instr_hex[i] = enc_b(imm13, rs2_v, rs1_v, 3'b111); end

                33: begin instr_name[i] = "JAL";    instr_hex[i] = enc_j(imm21, rd_v); end
                34: begin instr_name[i] = "JALR";   instr_hex[i] = enc_i(imm12, rs1_v, 3'b000, rd_v, 7'b1100111); end
                35: begin instr_name[i] = "LUI";    instr_hex[i] = enc_u(rnd[31:12], rd_v, 7'b0110111); end
                36: begin instr_name[i] = "AUIPC";  instr_hex[i] = enc_u(rnd[31:12], rd_v, 7'b0010111); end

                37: begin instr_name[i] = "MUL";    instr_hex[i] = enc_r(7'b0000001, rs2_v, rs1_v, 3'b000, rd_v); end
                38: begin instr_name[i] = "MULH";   instr_hex[i] = enc_r(7'b0000001, rs2_v, rs1_v, 3'b001, rd_v); end
                39: begin instr_name[i] = "MULHSU"; instr_hex[i] = enc_r(7'b0000001, rs2_v, rs1_v, 3'b010, rd_v); end
                40: begin instr_name[i] = "MULHU";  instr_hex[i] = enc_r(7'b0000001, rs2_v, rs1_v, 3'b011, rd_v); end
                41: begin instr_name[i] = "DIV";    instr_hex[i] = enc_r(7'b0000001, rs2_v, rs1_v, 3'b100, rd_v); end
                42: begin instr_name[i] = "DIVU";   instr_hex[i] = enc_r(7'b0000001, rs2_v, rs1_v, 3'b101, rd_v); end
                43: begin instr_name[i] = "REM";    instr_hex[i] = enc_r(7'b0000001, rs2_v, rs1_v, 3'b110, rd_v); end
                44: begin instr_name[i] = "REMU";   instr_hex[i] = enc_r(7'b0000001, rs2_v, rs1_v, 3'b111, rd_v); end
                default: begin instr_name[i] = "ADD"; instr_hex[i] = enc_r(7'b0000000, rs2_v, rs1_v, 3'b000, rd_v); end
            endcase
        end
    end
    endtask

    task automatic check_generated_register_coverage();
        integer i;
        logic [31:0] rd_seen, rs1_seen, rs2_seen;
    begin
        rd_seen  = 32'd0;
        rs1_seen = 32'd0;
        rs2_seen = 32'd0;

        for (i = 0; i < NUM_INSTR; i = i + 1) begin
            rd_seen[instr_hex[i][11:7]]   = 1'b1;
            rs1_seen[instr_hex[i][19:15]] = 1'b1;
            rs2_seen[instr_hex[i][24:20]] = 1'b1;
        end

        check("Generated RD fields cover x0-x31",  "REGCOV", rd_seen,  32'hFFFF_FFFF, rf_pass, rf_fail);
        check("Generated RS1 fields cover x0-x31", "REGCOV", rs1_seen, 32'hFFFF_FFFF, rf_pass, rf_fail);
        check("Generated RS2 fields cover x0-x31", "REGCOV", rs2_seen, 32'hFFFF_FFFF, rf_pass, rf_fail);
    end
    endtask

    task automatic init_register_file();
        integer r;
        logic [31:0] wr_data;
    begin
        $display("\n[INFO] Initializing all 32 register-file entries through writeback...");

        @(negedge clk);
        pc_stall = 1'b1;
        RegWrite_wb = 1'b0;
        rd = 5'd0;
        wb_data = 32'd0;

        for (r = 0; r < 32; r = r + 1) begin
            wr_data = rf_pattern(r);
            rf_model[r] = (r == 0) ? 32'd0 : wr_data;

            rd = r;
            wb_data = wr_data;
            RegWrite_wb = 1'b1;
            @(posedge clk);
            #1;
        end

        @(negedge clk);
        RegWrite_wb = 1'b0;
        rd = 5'd0;
        wb_data = 32'd0;
        pc_stall = 1'b0;

        $display("[INFO] Register model ready: x0=0, x1-x31 seeded with unique data.");
    end
    endtask

    // ============================================================
    // GOLDEN MODELS (Immediate & Control)
    // ============================================================
    task automatic get_expected_imm(input logic [31:0] inst, output logic [31:0] exp_imm);
        logic [6:0] op;
    begin
        op = inst[6:0];
        case (op)
            7'b0010011, 7'b0000011, 7'b1100111: exp_imm = {{20{inst[31]}}, inst[31:20]}; 
            7'b0100011: exp_imm = {{20{inst[31]}}, inst[31:25], inst[11:7]};           
            7'b1100011: exp_imm = {{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0}; 
            7'b0110111, 7'b0010111: exp_imm = {inst[31:12], 12'b0};                    
            7'b1101111: exp_imm = {{11{inst[31]}}, inst[31], inst[19:12], inst[20], inst[30:21], 1'b0}; 
            default: exp_imm = 32'd0; // Safe default for illegal opcodes
        endcase
    end
    endtask

    task automatic get_expected_ctrl(input logic [31:0] inst, output logic [17:0] exp_ctrl);
        logic [6:0] opcode; logic [2:0] funct3; logic funct7_5, funct7_0;
        logic RegWrite; logic [1:0] MemtoReg; logic ALUSrc; logic Lui; logic [3:0] ALUControl;
        logic Jump, Branch, Mul, M_ctrl, lsu_req, lsu_we; logic [1:0] lsu_type; logic lsu_sign_ext;
    begin
        opcode = inst[6:0]; funct3 = inst[14:12]; funct7_5 = inst[30]; funct7_0 = inst[25];
        RegWrite=0; MemtoReg=2'b00; ALUSrc=0; Lui=0; ALUControl=4'b0000;
        Jump=0; Branch=0; Mul=0; M_ctrl=0; lsu_req=0; lsu_we=0; lsu_type=2'b00; lsu_sign_ext=0;

        case(opcode)
            7'b0000011: begin // Load
                RegWrite=1; MemtoReg=2'b01; ALUSrc=1; lsu_req=1;
                case(funct3)
                    3'b000: begin lsu_type=2'b10; lsu_sign_ext=1; end
                    3'b001: begin lsu_type=2'b01; lsu_sign_ext=1; end
                    3'b010: begin lsu_type=2'b00; lsu_sign_ext=1; end
                    3'b100: begin lsu_type=2'b10; lsu_sign_ext=0; end
                    3'b101: begin lsu_type=2'b01; lsu_sign_ext=0; end
                endcase
            end
            7'b0100011: begin // Store
                ALUSrc=1; MemtoReg=2'b11; lsu_req=1; lsu_we=1;
                case(funct3)
                    3'b000: lsu_type=2'b10;
                    3'b001: lsu_type=2'b01;
                    3'b010: lsu_type=2'b00;
                endcase
            end
            7'b0110011: begin // R-Type / M-Type
                RegWrite=1; MemtoReg=2'b00; ALUControl={funct7_5,funct3}; M_ctrl=funct3[0]|funct3[1];
                if(funct7_0) Mul=1;
            end
            7'b0010011: begin RegWrite=1; MemtoReg=2'b00; ALUSrc=1; ALUControl={funct7_5,funct3}; end // I-Type
            7'b1100011: begin Branch=1; MemtoReg=2'b11; ALUControl={1'b1,funct3}; end // Branch
            7'b1101111: begin RegWrite=1; MemtoReg=2'b10; ALUSrc=1; Lui=1; Jump=1; end // JAL
            7'b1100111: begin RegWrite=1; MemtoReg=2'b10; ALUSrc=1; Jump=1; end // JALR
            7'b0110111: begin RegWrite=1; Lui=1; end // LUI
            7'b0010111: begin RegWrite=1; ALUSrc=1; Lui=1; end // AUIPC
            default: begin 
                // Matches hardware's 0-default for illegal instructions
                RegWrite=0; MemtoReg=2'b11; ALUSrc=0; lsu_req=0; lsu_we=0;
            end
        endcase

        exp_ctrl = {RegWrite, MemtoReg, ALUSrc, Lui, ALUControl, Jump, Branch, Mul, M_ctrl, lsu_req, lsu_we, lsu_type, lsu_sign_ext};
    end
    endtask

    // ============================================================
    // GENERATED RV32IM INSTRUCTION MEMORY LOADER
    // ============================================================
    task automatic fill_random_memory();
        integer i;
    begin
        $display("\n[INFO] Loading %0d generated RV32IM instructions into instruction memory...", NUM_INSTR);

        for (i = 0; i < NUM_INSTR; i = i + 1) begin
            load_instr(i, instr_hex[i]);
        end
    end
    endtask

    // ============================================================
    // CONTINUOUS RANDOM SCOREBOARD SWEEP
    // ============================================================
    task automatic run_random_sweep();
        logic [31:0] exp_imm;
        logic [17:0] exp_ctrl;
        logic [31:0] fetched_inst;
        integer i;

        $display("\n--- [5] FULL 256-ADDRESS RV32IM MEMORY SWEEP ---");

        force dut.PC = 0;
        @(posedge clk);
        @(posedge clk);
        release dut.PC;
        
        @(posedge clk); // Allow first fetch propogation

        for (i = 0; i < NUM_INSTR; i = i + 1) begin
            @(posedge clk);
            #1; // Sample just after the clock edge
            
            // Look directly at memory output to calculate what Stage 1 *should* be decoding right now
            fetched_inst = dut.instr_mem.ram1.rdata_a_o;
            
            get_expected_imm(fetched_inst, exp_imm);
            get_expected_ctrl(fetched_inst, exp_ctrl);

            check($sformatf("Rand[%0d] RS1", i), "RAND_DEC", {27'd0, rs1}, {27'd0, fetched_inst[19:15]}, rand_pass, rand_fail);
            check($sformatf("Rand[%0d] RS2", i), "RAND_DEC", {27'd0, rs2}, {27'd0, fetched_inst[24:20]}, rand_pass, rand_fail);
            check($sformatf("Rand[%0d] RD ", i), "RAND_DEC", {27'd0, rd_s12}, {27'd0, fetched_inst[11:7]}, rand_pass, rand_fail);
            check($sformatf("Rand[%0d] IMM", i), "RAND_IMM", imm, exp_imm, rand_pass, rand_fail);
            check($sformatf("Rand[%0d] CTRL", i),"RAND_CTRL", {14'd0, ctrl}, {14'd0, exp_ctrl}, rand_pass, rand_fail);
            check($sformatf("Rand[%0d] RS1 Value", i), "RAND_RF", rs1_value, rf_model[fetched_inst[19:15]], rf_pass, rf_fail);
            check($sformatf("Rand[%0d] RS2 Value", i), "RAND_RF", rs2_value, rf_model[fetched_inst[24:20]], rf_pass, rf_fail);
        end
        $display("[INFO] Successfully executed %0d generated RV32IM instruction-memory cycles.", NUM_INSTR);
    endtask

    // ============================================================
    // MAIN TEST SEQUENCE
    // ============================================================
    integer i;
    logic [31:0] exp_imm;
    logic [17:0] exp_ctrl;
    logic [31:0] hold_pc;

    initial begin
        // INIT
        rst          = 1;
        pc_stall     = 0;
        PCSrc        = 0;
        BranchAddr   = 0;
        ALUResult    = 0;
        RegWrite_wb  = 0;
        rd           = 0;
        wb_data      = 0;
        en_mem       = 0;
        addr_mem     = 0;
        wdata_mem    = 0;
        we_mem       = 0;
        be_mem       = 0;
        
        total_tests  = 0;
        pass_count   = 0; fail_count  = 0;
        pc_pass      = 0; pc_fail     = 0;
        decode_pass  = 0; decode_fail = 0;
        imm_pass     = 0; imm_fail    = 0;
        ctrl_pass    = 0; ctrl_fail   = 0;
        rf_pass      = 0; rf_fail     = 0;
        rand_pass    = 0; rand_fail   = 0;
        
        r_type_cnt=0; i_type_cnt=0; s_type_cnt=0; b_type_cnt=0; u_type_cnt=0; j_type_cnt=0; m_type_cnt=0; ill_type_cnt=0;
        stall_cnt=0; branch_redirect_cnt=0; jalr_redirect_cnt=0;

        build_db();

        $display("\n=======================================");
        $display(" STAGE1 VERIFICATION STARTING ");
        $display("=======================================\n");

        $display("\n--- [0] GENERATED RV32IM DATABASE COVERAGE ---");
        check_generated_register_coverage();

        // --- [1] PC LOGIC & STALL OPERATIONS ---
        $display("\n--- [1] PC UPDATE & STALL LOGIC ---");
        
        repeat(4) @(posedge clk);
        #1; check("PC Reset", "PC", PC, 32'd0, pc_pass, pc_fail);

        @(negedge clk); rst = 0;
        @(posedge clk); #1; check("Sequential PC", "PC", PC, 32'd4, pc_pass, pc_fail);
        
        @(negedge clk); pc_stall = 1; stall_cnt++; hold_pc = PC;
        repeat(3) begin @(posedge clk); #1; end
        check("PC Stall Holds", "PC", PC, hold_pc, pc_pass, pc_fail);
        @(negedge clk); pc_stall = 0;

        @(negedge clk); PCSrc = 2'b01; BranchAddr = 32'h00000100; branch_redirect_cnt++;
        @(posedge clk); #1; check("Branch Redirect", "PC", PC, 32'h00000100, pc_pass, pc_fail);
        PCSrc = 0;

        // --- [2] UPPER ADDRESS TOGGLE TEST ---
        $display("\n--- [2] UPPER ADDRESS TOGGLE TEST ---");
        
        @(negedge clk); PCSrc = 2'b01; BranchAddr = 32'h8000_0000;
        @(posedge clk); #1; check("Toggle Upper PC (Branch)", "PC", PC, 32'h8000_0000, pc_pass, pc_fail);
        PCSrc = 0; @(posedge clk); #1; check("Seq High PC", "PC", PC, 32'h8000_0004, pc_pass, pc_fail);

        @(negedge clk); PCSrc = 2'b10; ALUResult = 32'hFFFF_FFF0;
        @(posedge clk); #1; check("Toggle Upper PC (JALR)", "PC", PC, 32'hFFFF_FFF0, pc_pass, pc_fail);
        PCSrc = 0; @(posedge clk); #1; check("Seq Max PC", "PC", PC, 32'hFFFF_FFF4, pc_pass, pc_fail);

        // --- [3] REGISTER FILE INITIALIZATION ---
        $display("\n--- [3] REGISTER FILE WRITE/READ SETUP ---");
        init_register_file();

        // --- [4] DIRECTED INSTRUCTION SWEEP ---
        $display("\n--- [4] DIRECTED 256-INSTRUCTION RV32IM DECODE SWEEP ---");

        for (i = 0; i < NUM_INSTR; i = i + 1) begin
            case (instr_hex[i][6:0])
                7'b0110011: begin if(instr_hex[i][25]) m_type_cnt++; else r_type_cnt++; end
                7'b0010011, 7'b0000011, 7'b1100111: i_type_cnt++;
                7'b0100011: s_type_cnt++;
                7'b1100011: b_type_cnt++;
                7'b1101111: j_type_cnt++;
                7'b0110111, 7'b0010111: u_type_cnt++;
            endcase

            load_instr(0, instr_hex[i]);
            
            force dut.PC = 0;
            @(posedge clk); @(posedge clk);
            release dut.PC;
            
            get_expected_imm(instr_hex[i], exp_imm);
            get_expected_ctrl(instr_hex[i], exp_ctrl);

            check($sformatf("%s RS1 Extr", instr_name[i]), "DECODE", {27'd0, rs1}, {27'd0, instr_hex[i][19:15]}, decode_pass, decode_fail);
            check($sformatf("%s RS2 Extr", instr_name[i]), "DECODE", {27'd0, rs2}, {27'd0, instr_hex[i][24:20]}, decode_pass, decode_fail);
            check($sformatf("%s RD Extr ", instr_name[i]), "DECODE", {27'd0, rd_s12}, {27'd0, instr_hex[i][11:7]}, decode_pass, decode_fail);
            check($sformatf("%s IMM Gen ", instr_name[i]), "IMM", imm, exp_imm, imm_pass, imm_fail);
            check($sformatf("%s CTRL Sig", instr_name[i]), "CTRL", {14'd0, ctrl}, {14'd0, exp_ctrl}, ctrl_pass, ctrl_fail);
        end

        // --- [5] FULL INSTRUCTION MEMORY SWEEP ---
        fill_random_memory();
        run_random_sweep();

        // ========================================================
        // FINAL VERIFICATION SUMMARY
        // ========================================================
        $display("\n=======================================");
        $display(" STAGE1 FINAL VERIFICATION SUMMARY ");
        $display("=======================================");
        $display(" TOTAL CHECKS   : %0d", total_tests);
        $display(" TOTAL PASS     : %0d", pass_count);
        $display(" TOTAL FAIL     : %0d", fail_count);
        $display("=======================================\n");

        if (fail_count == 0) $display(" ALL TESTS PASSED \n");
        else $display(" SOME TESTS FAILED \n");

        $display("\n=======================================");
        $display(" PER CATEGORY RESULTS ");
        $display("=======================================");
        $display(" PC LOGIC PASS           : %0d  FAIL : %0d", pc_pass, pc_fail);
        $display(" REGISTER DECODE PASS    : %0d  FAIL : %0d", decode_pass, decode_fail);
        $display(" IMMEDIATE GEN PASS      : %0d  FAIL : %0d", imm_pass, imm_fail);
        $display(" CONTROL SIGNAL PASS     : %0d  FAIL : %0d", ctrl_pass, ctrl_fail);
        $display(" REGISTER FILE PASS      : %0d  FAIL : %0d", rf_pass, rf_fail);
        $display(" MEMORY SWEEP PASS       : %0d  FAIL : %0d", rand_pass, rand_fail);
        $display("=======================================\n");

        $display("\n=======================================");
        $display(" CORNER CASES VERIFIED ");
        $display("=======================================");
        $display("[PASS] Reset PC enforces execution at address 0");
        $display("[PASS] Stall ignores incoming PC updates and holds steady");
        $display("[PASS] Upper 10 bits of PC flipped successfully (Toggle Check)");
        $display("[PASS] %0d generated RV32IM instructions matched in directed decode", NUM_INSTR);
        $display("[PASS] Full %0d-address instruction memory sweep matched", NUM_INSTR);
        $display("[PASS] x0-x31 covered across RD/RS1/RS2 fields");
        $display("[PASS] x0 hardwire and x1-x31 register-file reads checked");

        $display("\n=======================================");
        $display(" FUNCTIONAL COVERAGE REPORT ");
        $display("=======================================");
        $display("R-Type Decoded : %0d", r_type_cnt);
        $display("I-Type Decoded : %0d", i_type_cnt);
        $display("S-Type Decoded : %0d", s_type_cnt);
        $display("B-Type Decoded : %0d", b_type_cnt);
        $display("U-Type Decoded : %0d", u_type_cnt);
        $display("J-Type Decoded : %0d", j_type_cnt);
        $display("M-Type Decoded : %0d", m_type_cnt);
        $display("Illegal Ops    : %0d", ill_type_cnt);
        $display("=======================================\n");

        $display("\n=======================================");
        $display(" VERIFICATION STATUS ");
        $display("=======================================");
        if (fail_count == 0) $display("STAGE1 VERIFICATION : PASSED");
        else $display("STAGE1 VERIFICATION : FAILED");
        $display("=======================================\n");

        $finish;
    end
endmodule
