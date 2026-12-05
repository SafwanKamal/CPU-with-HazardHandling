/*
Name: Safwan Kamal
R-Number: R-11980350
Assignment: Final Project
*/

module alu (
    input clk,
    input rst,
    input [31:0] busA,
    input [31:0] busB,
    input [4:0] opcode,
    output reg [31:0] result,
    output reg Z, N, C, V
);

    // We previously had the status flags as separate registers (Z_reg, N_reg, etc.)
    // Now we directly update the output flags (Z, N, C, V) in the combinational block.
    // Again, this is because we want to have consistent behavior with the result being updated in the combinational block.
    // and being registered on the clock edge in the central processing unit (CPU).


    // reg Z_reg, N_reg, C_reg, V_reg;
    // reg Z_next, N_next, C_next, V_next;



    reg [32:0] sum;      // 33 bits so bit 32 is the carry out
    reg [63:0] shifted;  // 64 bits so bit 32 is the last bit shifted out


    // flag registers, updated on the clock edge

    // we have transformed the ALU to be purely combinational for the result and flags,
    // So this block is not needed anymore
    // always @(posedge clk) begin
    //     if (rst) begin
    //         Z <= 0;
    //         N <= 0;
    //         C <= 0;
    //         V <= 0;
    //         result <= 0;
    //     end
    // end


    // result and next flags are combinational
    // flags default to their old value, so an instruction that
    // has a - in the appendix leaves that flag alone
    always @(*) begin

        // By default, the flags are cleared.
        Z = 0;
        N = 0;
        C = 0;
        V = 0;


        sum = 0;
        shifted = 0;
        result = 0;

        case (opcode)
        // Not keeping the LD instruction in the ALU,
        // Handling it from here is annoying
            // 5'h01: begin                            // LD
            //     result = busA;
            // end
            5'h03: begin                            // ADD
                sum = {1'b0, busA} + {1'b0, busB};
                result = sum[31:0];
                Z = (result == 0);
                N = result[31];
                C = sum[32];
                // V: inputs have the same sign but the result does not
                V = ~(busA[31] ^ busB[31]) & (busA[31] ^ result[31]);
            end
            5'h04: begin                            // SUB, A + ~B + 1
                sum = {1'b0, busA} + {1'b0, ~busB} + 1;
                result = sum[31:0];
                Z = (result == 0);
                N = result[31];
                C = sum[32];
                // V: inputs have different signs and result sign differs from A
                V = (busA[31] ^ busB[31]) & (busA[31] ^ result[31]);
            end
            5'h05: begin                            // AND
                result = busA & busB;
                Z = (result == 0);
            end
            5'h06: begin                            // OR
                result = busA | busB;
                Z = (result == 0);
            end
            5'h07: begin                            // XOR
                result = busA ^ busB;
                Z = (result == 0);
            end
            5'h08: begin                            // NOT
                result = ~busA;
                Z = (result == 0);
            end
            5'h09: begin                            // SL
                shifted = busA << busB;
                result = shifted[31:0];
                Z = (result == 0);
                // a shift by 0 shifts nothing out, so C holds
                if (busB != 0) C = shifted[32];
            end
            5'h0A: begin                            // SR
                result = busA >> busB;
                Z = (result == 0);
            end
            default: result = 0;
        endcase
    end

endmodule
