`timescale 1ns / 1ps

module tb_systolic_array;

    reg clk;
    reg rst_n;
    reg load_weight;
    reg signed [127:0] w_flat;
    reg signed [7:0] a_in_0, a_in_1, a_in_2, a_in_3;
    wire signed [31:0] psum_out_0, psum_out_1, psum_out_2, psum_out_3;

    systolic_array_4x4 dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .load_weight (load_weight),
        .w_flat      (w_flat),
        .a_in_0      (a_in_0),
        .a_in_1      (a_in_1),
        .a_in_2      (a_in_2),
        .a_in_3      (a_in_3),
        .psum_out_0  (psum_out_0),
        .psum_out_1  (psum_out_1),
        .psum_out_2  (psum_out_2),
        .psum_out_3  (psum_out_3)
    );

    // 10ns clock period (100 MHz)
    always #5 clk = ~clk;

    // Helper task to pack 4x4 weight matrix (row-major)
    task set_weight;
        input integer r, c;
        input signed [7:0] val;
        begin
            w_flat[(r*4 + c)*8 +: 8] = val;
        end
    endtask

    integer t;
    reg signed [7:0] A [0:3][0:3];

    initial begin
        $dumpfile("systolic_wave.vcd");
        $dumpvars(0, tb_systolic_array);

        clk = 0;
        rst_n = 0;
        load_weight = 0;
        w_flat = 128'd0;
        a_in_0 = 0; a_in_1 = 0; a_in_2 = 0; a_in_3 = 0;

        // Example signed INT8 Weight matrix W
        // [ 1, -2,  3,  4]
        // [ 5,  6, -7,  8]
        // [-1,  2,  3, -4]
        // [ 2,  1,  0,  3]
        set_weight(0,0,  1); set_weight(0,1, -2); set_weight(0,2,  3); set_weight(0,3,  4);
        set_weight(1,0,  5); set_weight(1,1,  6); set_weight(1,2, -7); set_weight(1,3,  8);
        set_weight(2,0, -1); set_weight(2,1,  2); set_weight(2,2,  3); set_weight(2,3, -4);
        set_weight(3,0,  2); set_weight(3,1,  1); set_weight(3,2,  0); set_weight(3,3,  3);

        // Example signed INT8 Activation matrix A
        A[0][0]= 2; A[0][1]= 1; A[0][2]=-1; A[0][3]= 3;
        A[1][0]= 0; A[1][1]= 4; A[1][2]= 2; A[1][3]=-2;
        A[2][0]= 3; A[2][1]=-3; A[2][2]= 1; A[2][3]= 5;
        A[3][0]= 1; A[3][1]= 2; A[3][2]= 4; A[3][3]=-1;

        // Reset pulse
        #12 rst_n = 1;

        // Load weights (1 cycle)
        @(negedge clk);
        load_weight = 1;
        @(negedge clk);
        load_weight = 0;

        // Stream skewed activations for 12 clock cycles
        $display("Cycle | Out0   Out1   Out2   Out3");
        $display("----------------------------------");
        for (t = 0; t < 12; t = t + 1) begin
            @(negedge clk);
            a_in_0 = (t - 0 >= 0 && t - 0 < 4) ? A[t - 0][0] : 8'sd0;
            a_in_1 = (t - 1 >= 0 && t - 1 < 4) ? A[t - 1][1] : 8'sd0;
            a_in_2 = (t - 2 >= 0 && t - 2 < 4) ? A[t - 2][2] : 8'sd0;
            a_in_3 = (t - 3 >= 0 && t - 3 < 4) ? A[t - 3][3] : 8'sd0;
            @(posedge clk);
            #1;
            $display("  %2d  | %5d  %5d  %5d  %5d", t, psum_out_0, psum_out_1, psum_out_2, psum_out_3);
        end

        $display("Simulation finished. Open systolic_wave.vcd in GTKWave.");
        $finish;
    end

endmodule