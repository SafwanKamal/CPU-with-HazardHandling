/*
Name: Safwan Kamal
R-Number: R-11980350
Assignment: Final Project
*/

// ROM and RAM are no longer instantiated here; they live in top.v and
// connected to the CPU through the ports below.
`include "alu.v"
`include "inst_decoder.v"
`include "reg_32_32.v"


module cpu(
    input wire clk,
    input wire rst,

    // ROM interface
    output wire [5:0]  ROM_addr,    // ROMaddr  (CPU -> ROM)
    input  wire [48:0] ROM_data,    // Data 49-bit (ROM -> CPU)
    output wire        ROM_rst,     // rst      (CPU -> ROM)

    // RAM interface
    output reg  [6:0]  RAM_addr,    // RAMaddr  (CPU -> RAM)
    output reg         RAM_CS,      // CS       (CPU -> RAM)
    output reg         RAM_OE,      // OE       (CPU -> RAM)
    output reg         RAM_WR,      // WR       (CPU -> RAM)
    inout  wire [31:0] RAM_data_bus // data 32-bit (bidirectional)
);

    // Instruction fetch stage registers
    reg [48:0] instruction_reg, instruction_next;
    reg [5:0] pc_reg, pc_next;


    // Instruction decode stage registers
    reg [4:0] opcode_exec_reg, opcode_exec_next;
    reg [4:0] src_reg1_reg, src_reg1_next;
    reg [4:0] src_reg2_reg, src_reg2_next;
    reg [4:0] dst_reg_reg, dst_reg_next;
    reg [31:0] immd_value_reg, immd_value_next;
    reg [1:0] addr_mode_exec_reg, addr_mode_exec_next;

    reg [31:0] busA_reg, busA_next;
    reg [31:0] busB_reg, busB_next;


    // RAM_CS, RAM_OE, RAM_WR, RAM_addr, RAM_data_bus are now module ports 
    reg [31:0] store_data_reg, store_data_next;


    // Instruction execute stage registers
    reg [31:0] alu_result_reg, alu_result_next;
    reg alu_Z_reg, alu_Z_next;
    reg alu_N_reg, alu_N_next;
    reg alu_C_reg, alu_C_next;
    reg alu_V_reg, alu_V_next;

    reg branch_taken_reg, branch_taken_next;

    reg [5:0] alu_result_addr_reg, alu_result_addr_next;

    reg [4:0] opcode_WB_reg, opcode_WB_next;

    reg [5:0] branch_target_WB_reg, branch_target_WB_next;

    reg [1:0] addr_mode_WB_reg, addr_mode_WB_next;



    // Instruction wires from the ROM and instruction decoder
    wire [48:0] instruction_wire;
    wire [4:0] opcode_wire, rs1_wire, rs2_wire, rd_wire;
    wire [4:0] src_reg1_wire;
    wire [4:0] src_reg2_wire;
    wire [4:0] dst_reg_wire;
    wire [31:0] immd_value_wire;
    wire [1:0] addr_mode_wire;
    wire [31:0] alu_result_wire;
    wire alu_Z_wire, alu_N_wire, alu_C_wire, alu_V_wire;


    // Register file variables
    // Asynchronous read, synchronous write
    reg [4:0] reg_AA, reg_BA, reg_DA;
    reg reg_RL;
    reg [31:0] reg_D;
    wire[31:0] reg_A;
    wire [31:0] reg_B;

    // ROM connections (ROM is instantiated in top.v)
    assign ROM_addr         = pc_reg;     // PC drives the ROM address
    assign instruction_wire = ROM_data;   // fetched instruction comes back from the ROM
    assign ROM_rst          = rst;        // CPU passes reset through to the ROM

    // RAM data bus (bidirectional).
    // Using RAM_OE instead of RAM_WR
    // because it seems safer
    // RAM is synchronous for both read and write
    assign RAM_data_bus = (RAM_WR == 1'b0) ? store_data_reg : 32'bZ;

    reg_32_32 reg_file (
        .clk(clk),
        .rst(rst),
        .AA(reg_AA),
        .BA(reg_BA),
        .DA(reg_DA),
        .RL(reg_RL),
        .D(reg_D),
        .A(reg_A),
        .B(reg_B)
    );

    // RAM is instantiated in top.v and driven through the RAM_* ports

    inst_decoder instruction_decoder(
        .clk(clk),
        .rst(rst),
        .opcode(opcode_wire),
        .src_reg1(src_reg1_wire),
        .src_reg2(src_reg2_wire),
        .dst_reg(dst_reg_wire),
        .immd_value(immd_value_wire),
        .addr_mode(addr_mode_wire),
        .instruction(instruction_reg)
    );

    alu alu(
        .clk(clk),
        .rst(rst),
        .busA(busA_reg),
        .busB(busB_reg),
        .opcode(opcode_exec_reg),
        .result(alu_result_wire),
        .Z(alu_Z_wire),
        .N(alu_N_wire),
        .C(alu_C_wire),
        .V(alu_V_wire)
    );

    // ------------------- Hazard detection / forwarding ------------------- //
    // Forwarding (EX -> ID): if the instruction in EX writes a register that the instruction in ID is reading, ID takes the EX result instead of the stale
    // register file value. (WB -> ID is handled inside the register file bypass.)
    wire ex_ld_mem = (opcode_exec_reg == 5'h01) && (addr_mode_exec_reg == 2'b01);   // LD from RAM in EX
    wire ex_writes = (opcode_exec_reg >= 5'h03 && opcode_exec_reg <= 5'h0A) ||       // ALU ops
                    (opcode_exec_reg == 5'h01 && !ex_ld_mem);                       // LD immediate
    wire [31:0] ex_result = (opcode_exec_reg == 5'h01) ? immd_value_reg : alu_result_wire;  // value EX will write back

    wire fwd_A = ex_writes && (dst_reg_reg == src_reg1_wire);


    // src2 is only a register in register mode; otherwise those bits are part of the literal
    wire fwd_B = ex_writes && (dst_reg_reg == src_reg2_wire) && (addr_mode_wire == 2'b10);



    // Stall (hold IF/ID for one cycle, send a NOP into EX) when:
    //  1. LD from RAM is in EX and the instruction in ID needs its result (data not ready until WB)
    //  2. LD from RAM is in EX and ST is in ID (RAM drives the bus in WB while ST would drive it in EX)
    //  3. ST is in EX and ST is in ID (WR must return high between stores for the RAM to see a new edge)
    wire id_is_st = (opcode_wire == 5'h02);
    wire ex_is_st = (opcode_exec_reg == 5'h02);
    wire id_reads_ex = (dst_reg_reg == src_reg1_wire) ||
                       (dst_reg_reg == src_reg2_wire && addr_mode_wire == 2'b10);
    wire stall = (ex_ld_mem && (id_reads_ex || id_is_st)) ||
                 (ex_is_st && id_is_st);

    always @(posedge rst or posedge clk) begin
        if (rst) begin
            instruction_reg <= 49'b0;
            pc_reg <= 6'b0;

            opcode_exec_reg <= 5'b0;
            src_reg1_reg <= 5'b0;
            src_reg2_reg <= 5'b0;
            dst_reg_reg <= 5'b0;
            immd_value_reg <= 32'b0;
            addr_mode_exec_reg <= 2'b0;

            busA_reg <= 32'b0;
            busB_reg <= 32'b0;
            alu_result_reg <= 32'b0;
            alu_result_addr_reg <= 32'b0;
            alu_Z_reg <= 1'b0;
            alu_N_reg <= 1'b0;
            alu_C_reg <= 1'b0;
            alu_V_reg <= 1'b0;

            store_data_reg <= 32'b0;

            branch_taken_reg <= 1'b0;
            branch_target_WB_reg <= 6'b0;

            opcode_WB_reg <= 5'b0;
            addr_mode_WB_reg <= 2'b0;   

            // Inactive high signal for RAM control signals
            // RAM_CS <= 1'b1;
            // RAM_OE <= 1'b1;
            // RAM_WR <= 1'b1;
            // RAM_addr <= 5'b0;
            // Probably don't need to initialize the ram signals, because we are not using them until the instruction decode stage,
            // and they will be set there. And initing them here might cause multiple driver issues
            // Not using the _reg, _next convention because I suspect there might be a 1 cycle delay if I do that,
            // and I want the RAM signals to be set in the same cycle as the instruction decode stage, 
            //so I am just using the RAM signals directly.


            // RAM_data_bus is a wire now; it is driven by the assign below the port wiring
        end else begin
            instruction_reg <= instruction_next;
            pc_reg <= pc_next;

            opcode_exec_reg <= opcode_exec_next;
            src_reg1_reg <= src_reg1_next;
            src_reg2_reg <= src_reg2_next;
            dst_reg_reg <= dst_reg_next;
            immd_value_reg <= immd_value_next;
            addr_mode_exec_reg <= addr_mode_exec_next;

            busA_reg <= busA_next;
            busB_reg <= busB_next;
            alu_result_reg <= alu_result_next;
            alu_result_addr_reg <= alu_result_addr_next;
            alu_Z_reg <= alu_Z_next;
            alu_N_reg <= alu_N_next;
            alu_C_reg <= alu_C_next;
            alu_V_reg <= alu_V_next;

            branch_taken_reg <= branch_taken_next;
            branch_target_WB_reg <= branch_target_WB_next;

            store_data_reg <= store_data_next;
            opcode_WB_reg <= opcode_WB_next;
            addr_mode_WB_reg <= addr_mode_WB_next;
        end
    end

    always @(*) begin

        // default values
        instruction_next = instruction_reg;
        pc_next = pc_reg;

        branch_taken_next = branch_taken_reg;
        branch_target_WB_next = branch_target_WB_reg;

        opcode_exec_next = opcode_exec_reg;
        src_reg1_next = src_reg1_reg;
        src_reg2_next = src_reg2_reg;
        dst_reg_next = dst_reg_reg;
        immd_value_next = immd_value_reg;
        addr_mode_exec_next = addr_mode_exec_reg;

        busA_next = busA_reg;
        busB_next = busB_reg;

        reg_AA = 5'b0;
        reg_BA = 5'b0;
        reg_DA = 5'b0;
        reg_D = 32'b0;
        reg_RL = 1'b0;

        RAM_CS = 1'b1; // default to not selected / not used
        RAM_OE = 1'b1;
        RAM_WR = 1'b1; 
        RAM_addr = 7'b0; // default address

        store_data_next = store_data_reg;

        opcode_WB_next = opcode_WB_reg;

        alu_result_next = alu_result_reg;
        alu_result_addr_next = alu_result_addr_reg;
        alu_Z_next = alu_Z_reg;
        alu_N_next = alu_N_reg;
        alu_C_next = alu_C_reg;
        alu_V_next = alu_V_reg;


        // -------------------Instruction Fetch Stage ------------------- //

        pc_next = pc_reg + 1'b1; // By default, increment the program counter
                                // But if we are branching, the program counter will be updated accordingly
        instruction_next = instruction_wire;



        // ------------- Instruction Decode Stage ----------------------//
        opcode_exec_next = opcode_wire;
        src_reg1_next = src_reg1_wire;
        src_reg2_next = src_reg2_wire;
        dst_reg_next = dst_reg_wire;
        immd_value_next = immd_value_wire;
        addr_mode_exec_next = addr_mode_wire;

        // Preparation for the ALU operation based on the addressing mode
        reg_AA = src_reg1_wire;
        reg_BA = src_reg2_wire; 
        // fwd_A / fwd_B pick the EX result over the register file when EX is about to write that register
        busA_next = fwd_A ? ex_result : reg_A;
        store_data_next = fwd_A ? ex_result : reg_A;
        busB_next = (addr_mode_wire == 2'b10) ? (fwd_B ? ex_result : reg_B) : immd_value_wire; // If we are in register addressing mode, busB is driven by the register file, otherwise it is driven by the immediate value
        
        
        // if (addr_mode_next == 2'b01) begin
        //     // Direct addressing mode
        //     // We need RAM data for the direct addressing mode
        //     // And no ALU bus needs to be driven
        //     // Active Low for RAM control signals
        //     RAM_CS = 1'b0;
        //     RAM_addr = immd_value_wire;

        //     // ST and LD instructions will change behavior
           
        //     // Technically NOT opcode can also be handled in direct addressing mode,
        //     // but it is not implemented here
        // end


        // -------------------Instruction Execute Stage ------------------- //

        alu_result_next = alu_result_wire;
        if (opcode_exec_reg >= 8'h03 && opcode_exec_reg <= 8'h0A) begin // ALU instructions
            alu_Z_next = alu_Z_wire;
            alu_N_next = alu_N_wire;
            alu_C_next = alu_C_wire;
            alu_V_next = alu_V_wire;
        end
        alu_result_addr_next = dst_reg_reg;
        RAM_addr = immd_value_reg[6:0]; // RAM address is driven by the immediate value, regardless if it is active or not

        branch_target_WB_next = immd_value_reg; // Passing the branch target from the execute stage to the write-back stages

        opcode_WB_next = opcode_exec_reg;
        addr_mode_WB_next = addr_mode_exec_reg;

        if (opcode_exec_reg == 8'h01) begin // LD instruction
            if (addr_mode_exec_reg == 2'b01) begin
                // Direct addressing mode
                RAM_CS = 1'b0;
                RAM_OE = 1'b0;
                RAM_WR = 1'b1;
            end else begin
                // Immediate addressing mode
                RAM_CS = 1'b1;
                RAM_OE = 1'b1;
                RAM_WR = 1'b1;
                alu_result_next = immd_value_reg;
            end
        end else if (opcode_exec_reg == 8'h02) begin // ST instruction
            RAM_CS = 1'b0;
            RAM_OE = 1'b1;
            RAM_WR = 1'b0;              // will write on the neg edge            
        end else if (opcode_exec_reg >= 8'h03 && opcode_exec_reg <= 8'h0A) begin // ALU instructions
            // ALU instructions will be handled in the ALU module
            // The ALU result will be written back to the register file in the write-back stage

        end else if (opcode_exec_reg == 8'h10 || opcode_exec_reg == 8'h11 || opcode_exec_reg == 8'h12) begin // Branch instructions
            // Handled Already
        end

        // Branch handling in the execute stage


        // ------------------- Stall ------------------- //
        // Hold the PC and the instruction in ID, and send a NOP (opcode 0) into EX. Placed after decode/execute so it overrides them, 
        // and before the flush below so a taken branch still wins over a stall.
        if (stall) begin
            pc_next          = pc_reg;
            instruction_next = instruction_reg;
            opcode_exec_next = 5'h00;
        end


        // -------------------Write-back Stage ------------------- //
        // We either write back to the register file or to RAM
        // Or we take a branch based on the ALU flags

        // branch_target_fetch_next = branch_target_WB_reg;


        if (opcode_WB_reg == 8'h10) begin // BZ
            if (alu_Z_reg == 1'b1) begin
                branch_taken_next = 1'b1;
                pc_next = branch_target_WB_reg;
            end
        end else if (opcode_WB_reg == 8'h11) begin // BNZ
            if (alu_Z_reg == 1'b0) begin
                branch_taken_next = 1'b1;
                pc_next = branch_target_WB_reg;
            end
        end else if (opcode_WB_reg == 8'h12) begin // BRA
            branch_taken_next = 1'b1;
            pc_next = branch_target_WB_reg;
        end else begin
            branch_taken_next = 1'b0;
         
            if (opcode_WB_reg >= 8'h03 && opcode_WB_reg <= 8'h0A) begin // ALU instructions
                reg_DA = alu_result_addr_reg;
                reg_RL = 1'b1;
                reg_D = alu_result_reg;
            end else if (opcode_WB_reg == 8'h01) begin // LD instruction -> Load from RAM / immediate
                reg_DA = alu_result_addr_reg; // This holds the destination register for the LD instruction
                reg_RL = 1'b1;
                if (addr_mode_WB_reg == 2'b01) begin
                    reg_D = RAM_data_bus; // Data from RAM is now stablized and can be written back to the register file
                end else begin
                    reg_D = alu_result_reg; // Load immediate value into the destination register
                end
            end else if (opcode_WB_reg == 8'h02) begin // ST instruction -> Store to RAM
                // No write back to the register file for ST instruction
                reg_RL = 1'b0;
                // Handled through the RAM control signals in the execute stage
                // and previous assign of RAM_data_bus
            end

        end

        if (branch_taken_next == 1'b1) begin
            // flush out the pipeline stages when a branch is taken
            opcode_exec_next = 8'h00;
            opcode_WB_next = 8'h00; 
            instruction_next = 1'b0;

            // Clearning other signals in the pipeline that can effect program execution
            // even if commands are flused out
            RAM_CS = 1'b1;
            RAM_OE = 1'b1;
            RAM_WR = 1'b1;
            alu_Z_next = alu_Z_reg;
            alu_N_next = alu_N_reg;
            alu_C_next = alu_C_reg;
            alu_V_next = alu_V_reg;
        end
    end


endmodule