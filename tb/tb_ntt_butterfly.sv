`timescale 1ns/1ps
module tb_ntt_butterfly;
    import mlkem_pkg::*;

    logic clk = 0;
    logic rst_n, valid_in, mode, valid_out;
    logic [COEFF_W-1:0] a, b, c, x, y;
    logic [BF_LAT-1:0] due;
    // FIFO for ordered results, independent of the valid timing check.
    logic [2*COEFF_W-1:0] fifo [0:BF_LAT];
    int head = 0, tail = 0, cycle = 0, checked = 0;

    always #5 clk = ~clk;
    ntt_butterfly dut (.*);

    task automatic step(input bit reset, enable, gs, input int u, v, w);
        int t, ex, ey;
        rst_n = !reset;
        valid_in = enable;
        mode = gs;
        a = COEFF_W'(u);
        b = COEFF_W'(v);
        c = COEFF_W'(w);
        due = reset ? '0 : (due << 1) | BF_LAT'(enable);
        if (reset) begin
            head = 0;
            tail = 0;
        end else if (enable) begin
            t = (v * w) % Q;
            ex = gs ? (u + v) % Q : (u + t) % Q;
            ey = gs ? ((v + Q - u) * w) % Q : (u + Q - t) % Q;
            fifo[tail] = {COEFF_W'(ex), COEFF_W'(ey)};
            tail = (tail + 1) % (BF_LAT + 1);
        end
        @(negedge clk);
        cycle++;
        if (valid_out !== due[BF_LAT-1])
            $fatal(1, "butterfly cycle %0d valid expected %b", cycle, due[BF_LAT-1]);
        if (valid_out) begin
            if (head == tail || {x,y} !== fifo[head] || int'(x) >= Q || int'(y) >= Q)
                $fatal(1, "butterfly cycle %0d got (%0d,%0d), expected (%0d,%0d)",
                       cycle, x, y, fifo[head][2*COEFF_W-1:COEFF_W], fifo[head][COEFF_W-1:0]);
            head = (head + 1) % (BF_LAT + 1);
            checked++;
        end
    endtask

    initial begin
        step(1, 0, 0, 0, 0, 0);
        step(0, 1, 0, Q-1, Q-1, Q-1);
        repeat (BF_LAT) step(0, 0, 1, 0, 0, 0);
        step(0, 1, 1, 0, 1, Q-1);
        step(0, 1, 0, 0, 0, 0);
        step(0, 1, 1, Q-1, 0, 1);
        for (int i = 0; i < 400000; i++)
            step(i == 5000, i < 100000 || $urandom_range(3) != 0, i[0],
                 $urandom_range(Q-1), $urandom_range(Q-1), $urandom_range(Q-1));
        repeat (BF_LAT) step(0, 0, 0, 0, 0, 0);
        if (head != tail) $fatal(1, "butterfly did not drain");
        $display("PASS butterfly: %0d results", checked);
        $finish;
    end
endmodule
