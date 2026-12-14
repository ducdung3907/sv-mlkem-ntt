`timescale 1ns/1ps
module tb_ntt_modmul;
    import mlkem_pkg::*;
`ifdef NONPIPE
    localparam int LAT = 1;
`else
    localparam int LAT = MUL_LAT;
`endif

    logic clk = 0;
    logic rst_n, valid_in, valid_out;
    logic [COEFF_W-1:0] a, b, x;
    logic [LAT-1:0] due;
    int expected [0:LAT-1];
    int cycle = 0;
    int checked = 0;

    always #5 clk = ~clk;
    ntt_modmul dut (.*);

    task automatic step(input bit reset, enable, input int u, v);
        rst_n = !reset;
        valid_in = enable;
        a = COEFF_W'(u);
        b = COEFF_W'(v);
        due = reset ? '0 : (due << 1) | LAT'(enable);
        for (int i = LAT-1; i > 0; i--)
            expected[i] = expected[i-1];
        expected[0] = (u * v) % Q;
        @(negedge clk);
        cycle++;
        if (valid_out !== due[LAT-1])
            $fatal(1, "mul valid at cycle %0d expected %b", cycle, due[LAT-1]);
        if (valid_out) begin
            if (x !== COEFF_W'(expected[LAT-1]) || int'(x) >= Q)
                $fatal(1, "mul cycle %0d got %0d expected %0d", cycle, x, expected[LAT-1]);
            checked++;
        end
    endtask

    initial begin
        step(1, 0, 0, 0);
        step(0, 1, Q-1, Q-1);
        repeat (LAT) step(0, 0, 0, 0);
        if ($test$plusargs("full")) begin
            for (int i = 0; i < Q; i++)
                for (int j = 0; j < Q; j++)
                    step(0, 1, i, j);
            repeat (LAT) step(0, 0, 0, 0);
            if (checked != Q*Q + 1) $fatal(1, "missing exhaustive products");
        end
        for (int i = 0; i < 20000; i++)
            step(i == 10000, i < 5000 || $urandom_range(3) != 0,
                 $urandom_range(Q-1), $urandom_range(Q-1));
        repeat (LAT) step(0, 0, 0, 0);
        $display("PASS modmul: latency %0d, %0d products", LAT, checked);
        $finish;
    end
endmodule
