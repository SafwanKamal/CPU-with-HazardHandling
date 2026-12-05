/*
Name: Safwan Kamal
R-Number: R-11980350
Assignment: Final Project
*/

module reg_32_32 (
    input clk,
    input rst,
    input [4:0] AA,
    input [4:0] BA,
    input [4:0] DA,
    input [31:0] D,
    input RL,
    output wire [31:0] A,
    output wire [31:0] B
);

    // Read is asynchronous, while write is synchronous
    reg [31:0] mem [0:31];
    integer i;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1) begin
                mem[i] <= 32'b0;
            end
        end else begin
            if (RL) begin
                mem[DA] <= D;
            end
        end
    end


    // assign A = mem[AA];
    // assign B = mem[BA];

    // Edge case: 
    // If a write is happening to the same address as a read, read happens earlier than the write,
    // because read is asynchronous while write is synchronous
    // ex. 
    // add r1, r2, r3    // writes r1
    // xor r5, r6, r7    // unrelated
    // sub r4, r1, r8    // reads r1
    // So, we have to handle that case explicitly in the read logic
    assign A = (RL && AA == DA) ? D : mem[AA];
    assign B = (RL && BA == DA) ? D : mem[BA];

endmodule