/*
Name: Safwan Kamal
R-Number: R-11980350
Assignment: Final Project
*/

module RAM(
    input wire clk, rst,
    input wire CS, OE, WR,
    input wire [6:0] addr,
    inout wire [31:0] data_bus
);

    reg [31:0] mem [0:127];
    reg WR_reg, CS_reg, OE_reg;
    reg [31:0] data_bus_reg;


    integer i;

    // The signals are active low
    always @(posedge rst or posedge clk) begin
        if (rst) begin
            for(i = 0; i < 128; i = i + 1) begin
                mem[i] <= 0;
                data_bus_reg <= 32'hZ;
                WR_reg <= 1'b1;
                CS_reg <= 1'b1;
                OE_reg <= 1'b1;
            end
        end else begin
            WR_reg <= WR;
            CS_reg <= CS;
            OE_reg <= OE;
            if (CS) begin
                data_bus_reg <= 32'hZ; // High impedance when chip is not selected
            end else begin
                if (OE) begin
                    data_bus_reg <= 32'hZ; // Same for output enable, high impedance when not enabled
                end else begin
                    data_bus_reg <= mem[addr];
                end

                if (WR == 0 && WR_reg == 1) begin
                    mem[addr] <= data_bus;
                end
            end
        end
    end

    assign data_bus = (OE_reg == 0 && CS_reg == 0) ? data_bus_reg : 32'hZ;

endmodule
