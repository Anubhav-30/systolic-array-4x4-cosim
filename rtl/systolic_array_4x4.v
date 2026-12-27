`timescale 1ns / 1ps

module systolic_array_4x4 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        load_weight,
    // Flattened 4x4 INT8 weights: W[row][col] -> w_flat[(row*4 + col)*8 +: 8]
    input  wire signed [127:0] w_flat,
    // 4 INT8 activations entering left edge (rows 0..3)
    input  wire signed [7:0]   a_in_0,
    input  wire signed [7:0]   a_in_1,
    input  wire signed [7:0]   a_in_2,
    input  wire signed [7:0]   a_in_3,
    // 4 INT32 partial sums exiting bottom edge (cols 0..3)
    output wire signed [31:0]  psum_out_0,
    output wire signed [31:0]  psum_out_1,
    output wire signed [31:0]  psum_out_2,
    output wire signed [31:0]  psum_out_3
);

    // Internal horizontal activation wires: 4 rows x 5 stages
    wire signed [7:0]  a_wire    [0:3][0:4];
    // Internal vertical partial sum wires: 5 stages x 4 cols
    wire signed [31:0] psum_wire [0:4][0:3];

    // Drive left edge activations
    assign a_wire[0][0] = a_in_0;
    assign a_wire[1][0] = a_in_1;
    assign a_wire[2][0] = a_in_2;
    assign a_wire[3][0] = a_in_3;

    // Drive top edge partial sums to 0
    assign psum_wire[0][0] = 32'sd0;
    assign psum_wire[0][1] = 32'sd0;
    assign psum_wire[0][2] = 32'sd0;
    assign psum_wire[0][3] = 32'sd0;

    // Instantiate 4x4 PE grid
    genvar r, c;
    generate
        for (r = 0; r < 4; r = r + 1) begin : ROW
            for (c = 0; c < 4; c = c + 1) begin : COL
                wire signed [7:0] w_elem = w_flat[(r*4 + c)*8 +: 8];
                pe_cell u_pe (
                    .clk         (clk),
                    .rst_n       (rst_n),
                    .load_weight (load_weight),
                    .w_in        (w_elem),
                    .a_in        (a_wire[r][c]),
                    .psum_in     (psum_wire[r][c]),
                    .a_out       (a_wire[r][c+1]),
                    .psum_out    (psum_wire[r+1][c])
                );
            end
        end
    endgenerate

    // Connect bottom edge outputs
    assign psum_out_0 = psum_wire[4][0];
    assign psum_out_1 = psum_wire[4][1];
    assign psum_out_2 = psum_wire[4][2];
    assign psum_out_3 = psum_wire[4][3];

endmodule