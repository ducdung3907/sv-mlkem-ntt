`timescale 1ns/1ps
module tb_ntt_modsub;
    import mlkem_pkg::*;
    logic [COEFF_W-1:0] a, b, x;
    ntt_modsub dut (.a(a), .b(b), .x(x));

    initial begin
        for (int i = 0; i < Q; i++) begin
            a = COEFF_W'(i);
            for (int j = 0; j < Q; j++) begin
                b = COEFF_W'(j);
                #1;
                if (x !== COEFF_W'((i + Q - j) % Q))
                    $fatal(1, "modsub(%0d,%0d) got %0d expected %0d", i, j, x, (i + Q - j) % Q);
            end
        end
        $display("PASS modsub: %0d pairs", Q*Q);
        $finish;
    end
endmodule
