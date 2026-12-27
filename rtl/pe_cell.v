`timescale 1ns / 1ps

module pe_cell (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        load_weight,   // 1 = latch new weight, 0 = hold
    input  wire signed [7:0]  w_in,   // INT8 weight input
    input  wire signed [7:0]  a_in,   // INT8 activation input (from left)
    input  wire signed [31:0] psum_in,// INT32 partial sum input (from top)
    output reg  signed [7:0]  a_out,  // INT8 activation passed right
    output reg  signed [31:0] psum_out// INT32 partial sum passed down
);

    reg signed [7:0] weight_reg;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            weight_reg <= 8'sd0;
            a_out      <= 8'sd0;
            psum_out   <= 32'sd0;
        end else if (load_weight) begin
            weight_reg <= w_in;
            a_out      <= 8'sd0;
            psum_out   <= 32'sd0;
        end else begin
            // Multiply-Accumulate (MAC) with automatic sign extension
            psum_out   <= psum_in + (a_in * weight_reg);
            a_out      <= a_in;
        end
    end

endmodule