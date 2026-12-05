/*
Name: Safwan Kamal
R-Number: R-11980350
Assignment: Final Project
*/

// Testbench for the CPU. Only clk and rst go into top, same as the diagram,
// top has the CPU, ROM and RAM inside it.
// Running 3 programs here, the instListV3.asm that is already in the ROM,
// then a hazard test and a loop test that I wrote and put through crASM.
// The asm for those two is in the comments next to each line.
// Run with: iverilog -o build/tb.out tb.v   then   vvp build/tb.out
// vcd file shows up wherever vvp is run from

`timescale 1ns/1ps
`include "top.v"

module tb;

    reg clk;
    reg rst;

    integer i;
    integer errors;

    top dut(
        .clk(clk),
        .rst(rst)
    );

    initial clk = 0;
    always #5 clk = ~clk;   // 10ns period


    // printing the opcode in every stage each cycle so I can follow the pipeline
    // doing it on the negedge since everything has settled by then
    always @(negedge clk) begin
        if (!rst) begin
            $display("t=%0t  pc=%0d  ID_op=%h  EX_op=%h  WB_op=%h  stall=%b  | RL=%b r%0d <= %h",
                $time, dut.cpu.pc_reg, dut.cpu.opcode_wire, dut.cpu.opcode_exec_reg,
                dut.cpu.opcode_WB_reg, dut.cpu.stall,
                dut.cpu.reg_RL, dut.cpu.reg_DA, dut.cpu.reg_D);
        end
    end


    // checks a register against what it should be
    task check_reg(input [4:0] r, input [31:0] expected);
        begin
            if (dut.cpu.reg_file.mem[r] === expected)
                $display("  PASS  r%0d = %h", r, expected);
            else begin
                $display("  FAIL  r%0d = %h  (expected %h)", r, dut.cpu.reg_file.mem[r], expected);
                errors = errors + 1;
            end
        end
    endtask

    // same but for RAM
    task check_ram(input [6:0] a, input [31:0] expected);
        begin
            if (dut.ram.mem[a] === expected)
                $display("  PASS  RAM[%0d] = %h", a, expected);
            else begin
                $display("  FAIL  RAM[%0d] = %h  (expected %h)", a, dut.ram.mem[a], expected);
                errors = errors + 1;
            end
        end
    endtask


    initial begin
        $dumpfile("tb.vcd");
        $dumpvars(0, tb);

        errors = 0;

        // ------------- Program 1: instListV3.asm -------------
        // ROM already loads this one on reset, so just reset and let it go
        $display("\n========== Program 1: instListV3.asm ==========");
        rst = 1;
        repeat (2) @(posedge clk);

        // Everything resets to 0, so most of the results would just be 0 too, which
        // doesn't really show anything. So I'm putting each register's own number in it
        // (r5 = 5, r10 = 10...) and a value in RAM[0].
        // Has to be done right after rst goes low, if rst is still high it just clears it again.
        // Doing it on the negedge so there's no clock edge at the same time.
        @(negedge clk);
        rst = 0;
        for (i = 0; i < 32; i = i + 1)
            dut.cpu.reg_file.mem[i] = i;
        dut.ram.mem[0] = 32'hCAFEF00D;   // $200 is RAM[0] since only the low 7 bits are used

        // ends in an infinite loop at loop: anyway, 40 cycles is plenty
        repeat (40) @(posedge clk);
        #1;

        $display("---- Program 1 results ----");
        check_ram(0,  32'hCAFEF00D);   // ld then st to $200, same value goes back
        check_reg(31, 32'h00000012);   // add r31, r8, r10      8 + 10
        check_reg(1,  32'h00000003);   // add r1, r2, #1        2 + 1
        check_reg(3,  32'hFFFFFFFF);   // sub r3, r4, r5        4 - 5 = -1
        check_reg(6,  32'h00000006);   // sub r6, r7, #1        7 - 1
        check_reg(9,  32'hFFFFFFF5);   // not r9, r10           ~10
        check_reg(11, 32'hDEADBEE3);   // xor r11, r12, #$DEADBEEF
        check_reg(13, 32'h00000001);   // xor r13, r14, r15     14 ^ 15
        check_reg(16, 32'h00000001);   // and r16, r17, #1      17 & 1
        check_reg(18, 32'h00000010);   // and r18, r19, r20     19 & 20
        check_reg(21, 32'hAAAAAABE);   // or  r21, r22, #$AAAAAAAA
        check_reg(23, 32'h00000019);   // or  r23, r24, r25     24 | 25
        check_reg(26, 32'h00000000);   // sr  r26, r27, r5      27 >> 5, the #1 one gets overwritten
        check_reg(28, 32'h40000000);   // sl  r28, r29, r30     29 << 30, same here
        // last sl isn't 0 so Z = 0, bnz should just keep jumping to itself
        if (dut.cpu.pc_reg >= 18 && dut.cpu.pc_reg <= 22)
            $display("  PASS  CPU is looping at loop: (pc = %0d)", dut.cpu.pc_reg);
        else begin
            $display("  FAIL  pc = %0d, expected it to be stuck around loop: (18)", dut.cpu.pc_reg);
            errors = errors + 1;
        end


        // ------------- Program 2: hazard test -------------
        // each instruction uses the one right before it, so this hits the forwarding,
        // the register file bypass, all 3 stalls, and the flush when bz is taken
        $display("\n========== Program 2: hazard test ==========");
        rst = 1;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 0;

        // writing the new program over the ROM, after rst for the same reason as above
        // (otherwise the ROM puts instListV3 back). Clearing it first so the rest is NOPs
        for (i = 0; i < 64; i = i + 1)
            dut.rom.mem[i] = 49'h0;
        dut.rom.mem[0]  = 49'h0100100000005;   //       ld   r1, #5
        dut.rom.mem[1]  = 49'h0302200000001;   //       add  r2, r1, #1     forward from EX
        dut.rom.mem[2]  = 49'h0384300000001;   //       add  r3, r2, r1     forward from EX + reg file bypass
        dut.rom.mem[3]  = 49'h0246000000010;   //       st   r3, $10        store data forwarded
        dut.rom.mem[4]  = 49'h0244000000011;   //       st   r2, $11        st after st, stall
        dut.rom.mem[5]  = 49'h0140400000010;   //       ld   r4, $10
        dut.rom.mem[6]  = 49'h0308500000000;   //       add  r5, r4, #0     needs ld result right away, stall
        dut.rom.mem[7]  = 49'h0140600000011;   //       ld   r6, $11
        dut.rom.mem[8]  = 49'h024C000000012;   //       st   r6, $12        st after ld, stall
        dut.rom.mem[9]  = 49'h040A70000000B;   //       sub  r7, r5, #11    = 0 so Z = 1
        dut.rom.mem[10] = 49'h100000000000D;   //       bz   #skip          taken
        dut.rom.mem[11] = 49'h0100800000063;   //       ld   r8, #99        shouldn't run
        dut.rom.mem[12] = 49'h0100900000063;   //       ld   r9, #99        shouldn't run
        dut.rom.mem[13] = 49'h038EA00000003;   // skip: add  r10, r7, r3
        dut.rom.mem[14] = 49'h120000000000E;   // end:  bra  #end

        repeat (40) @(posedge clk);
        #1;

        $display("---- Program 2 results ----");
        check_reg(1,  32'd5);
        check_reg(2,  32'd6);          // 5 + 1
        check_reg(3,  32'd11);         // 6 + 5
        check_ram(16, 32'd11);         // $10 is hex so 16
        check_ram(17, 32'd6);
        check_reg(4,  32'd11);
        check_reg(5,  32'd11);
        check_reg(6,  32'd6);
        check_ram(18, 32'd6);
        check_reg(7,  32'd0);
        check_reg(8,  32'd0);          // got flushed
        check_reg(9,  32'd0);          // got flushed
        check_reg(10, 32'd11);         // 0 + 11


        // ------------- Program 3: loop test -------------
        // 5+4+3+2+1 with bnz, so the branch back is taken 4 times and falls through once.
        // then the sum goes to RAM and gets loaded back
        $display("\n========== Program 3: loop test ==========");
        rst = 1;
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 0;

        for (i = 0; i < 64; i = i + 1)
            dut.rom.mem[i] = 49'h0;
        dut.rom.mem[0]  = 49'h0100100000005;   //       ld   r1, #5         counter
        dut.rom.mem[1]  = 49'h0100200000000;   //       ld   r2, #0         sum
        dut.rom.mem[2]  = 49'h0384200000001;   // loop: add  r2, r2, r1
        dut.rom.mem[3]  = 49'h0402100000001;   //       sub  r1, r1, #1     sets Z when it hits 0
        dut.rom.mem[4]  = 49'h1100000000002;   //       bnz  #loop
        dut.rom.mem[5]  = 49'h0244000000020;   //       st   r2, $20
        dut.rom.mem[6]  = 49'h0140300000020;   //       ld   r3, $20
        dut.rom.mem[7]  = 49'h070640000000F;   //       xor  r4, r3, #15    15 ^ 15 = 0
        dut.rom.mem[8]  = 49'h100000000000A;   //       bz   #done          taken
        dut.rom.mem[9]  = 49'h0100500000BAD;   //       ld   r5, #$BAD      shouldn't run
        dut.rom.mem[10] = 49'h120000000000A;   // done: bra  #done

        // loop takes a while because of the flushes, so giving it more time
        repeat (80) @(posedge clk);
        #1;

        $display("---- Program 3 results ----");
        check_reg(1,  32'd0);          // counter down to 0
        check_reg(2,  32'd15);
        check_ram(32, 32'd15);         // $20 = 32
        check_reg(3,  32'd15);
        check_reg(4,  32'd0);
        check_reg(5,  32'd0);          // got flushed


        if (errors == 0)
            $display("\n========== ALL TESTS PASSED ==========\n");
        else
            $display("\n========== %0d TEST(S) FAILED ==========\n", errors);

        $finish;
    end

endmodule
