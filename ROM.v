/*
Name: Safwan Kamal
R-Number: R-11980350
Assignment: Final Project
*/

module ROM(
    input wire clk, rst,
    input wire CS,
    input wire [5:0] addr,
    output reg [48:0] data_out
);

    reg [48:0] mem [0:63];

    integer i;

    always @(posedge rst or posedge clk) begin
        // clocked reset
        if (rst) begin
        // Assembled instructions from instListV3.asm (output of crASM, built on 64-bit Linux)
            mem[0]  <= 49'h01001_ABCDEF12; // start: ld   r1, #$ABCDEF12
            mem[1]  <= 49'h01401_00000200; //        ld   r1, $200
            mem[2]  <= 49'h02420_00000200; //        st   r1, $200
            mem[3]  <= 49'h0391F_0000000A; //        add  r31, r8, r10
            mem[4]  <= 49'h03041_00000001; //        add  r1, r2, #1
            mem[5]  <= 49'h04883_00000005; //        sub  r3, r4, r5
            mem[6]  <= 49'h040E6_00000001; //        sub  r6, r7, #1
            mem[7]  <= 49'h08949_00000000; //        not  r9, r10
            mem[8]  <= 49'h0718B_DEADBEEF; //        xor  r11, r12, #$DEADBEEF
            mem[9]  <= 49'h079CD_0000000F; //        xor  r13, r14, r15
            mem[10] <= 49'h05230_00000001; //        and  r16, r17, #1
            mem[11] <= 49'h05A72_00000014; //        and  r18, r19, r20
            mem[12] <= 49'h062D5_AAAAAAAA; //        or   r21, r22, #$AAAAAAAA
            mem[13] <= 49'h06B17_00000019; //        or   r23, r24, r25
            mem[14] <= 49'h0A37A_00000001; //        sr   r26, r27, #1
            mem[15] <= 49'h0AB7A_00000005; //        sr   r26, r27, r5
            mem[16] <= 49'h093BC_00000001; //        sl   r28, r29, #1
            mem[17] <= 49'h09BBC_0000001E; //        sl   r28, r29, r30
            mem[18] <= 49'h11000_00000012; // loop:  bnz  #loop (addr 0x12)
            mem[19] <= 49'h10000_00000012; //        bz   #loop (addr 0x12)
            mem[20] <= 49'h12000_00000012; //        bra  #loop (addr 0x12)

            // Zero-fill remaining ROM locations (NOPs)
            for (i = 21; i < 64; i = i + 1) begin
                mem[i] <= 49'd0;
            end
        end
    end

    always @(*) begin
        if (CS) begin
            data_out = 48'b0;
        end else begin
            data_out = mem[addr];
        end
    end

endmodule
