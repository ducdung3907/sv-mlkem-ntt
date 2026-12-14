`timescale 1ns/1ps
module tb_ntt_div2;
    import mlkem_pkg::*;
    logic [COEFF_W-1:0] a, x;
    ntt_div2 dut (.a(a), .x(x));

    initial begin
        for (int i = 0; i < Q; i++) begin
            a = COEFF_W'(i);
            #1;
            if ($isunknown(x) || int'(x) >= Q || (2 * int'(x)) % Q != i)
                $fatal(1, "div2(%0d) got %0d", i, x);
        end
        $display("PASS div2: %0d values", Q);
        $finish;
    end
endmodule
