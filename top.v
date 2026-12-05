/*
Name: Safwan Kamal
R-Number: R-11980350
Assignment: Final Project
*/

// Top-level module: wires the CPU, ROM, and RAM together as shown in the
// project block diagram. The testbench drives clk and rst into this module.
`include "cpu.v"
`include "ROM.v"
`include "RAM.v"

module top(
    input wire clk,
    input wire rst
);

    // CPU <-> ROM
    wire [5:0]  ROM_addr;       // ROMaddr
    wire [48:0] ROM_data;       // Data (49-bit)
    wire        ROM_rst;        // rst from CPU to ROM

    // CPU <-> RAM
    wire [6:0]  RAM_addr;       // RAMaddr
    wire        RAM_CS;         // CS
    wire        RAM_OE;         // OE
    wire        RAM_WR;         // WR
    wire [31:0] RAM_data_bus;   // data (32-bit, bidirectional)

    cpu cpu(
        .clk(clk),
        .rst(rst),
        .ROM_addr(ROM_addr),
        .ROM_data(ROM_data),
        .ROM_rst(ROM_rst),
        .RAM_addr(RAM_addr),
        .RAM_CS(RAM_CS),
        .RAM_OE(RAM_OE),
        .RAM_WR(RAM_WR),
        .RAM_data_bus(RAM_data_bus)
    );

    ROM rom(
        .clk(clk),
        .rst(ROM_rst),      // reset comes through the CPU per the diagram
        .CS(1'b0),          // always selected (same as before)
        .addr(ROM_addr),
        .data_out(ROM_data)
    );

    RAM ram(
        .clk(clk),
        .rst(rst),
        .CS(RAM_CS),
        .OE(RAM_OE),
        .WR(RAM_WR),
        .addr(RAM_addr),
        .data_bus(RAM_data_bus)
    );

endmodule
