/*
Name: Safwan Kamal
R-Number: R-11980350
Assignment: Final Project
*/
module inst_decoder(
    input wire [48:0] instruction,
    input wire clk, rst,
    output reg [4:0] opcode,
    output reg [4:0] src_reg1,
    output reg [4:0] src_reg2,
    output reg [4:0] dst_reg,
    output reg [31:0] immd_value,
    output reg [1:0] addr_mode
);

    // Combinational logic for instruction decoding
    // Becuase I want to be consistent, I am making this module combinational similar to the ROM

    always @(*) begin
        opcode = instruction[48:44];
        addr_mode = instruction[43:42];
        src_reg1 = instruction[41:37];
        dst_reg = instruction[36:32];
        src_reg2 = instruction[4:0];
        immd_value = instruction[31:0];
    end


endmodule 