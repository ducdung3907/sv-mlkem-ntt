`timescale 1ns/1ps
module tb_ntt_zeta_rom;
    import mlkem_pkg::*;
    logic clk = 0;
    logic [ZETA_AW-1:0] addr;
    logic [COEFF_W-1:0] x;
    int exponent, expected, previous;

    always #5 clk = ~clk;
    ntt_zeta_rom dut (.*);

    initial begin
        for (int i = 0; i < ZETA_N; i++) begin
            addr = ZETA_AW'(i);
            exponent = 0;
            for (int j = 0; j < ZETA_AW; j++)
                exponent = 2 * exponent + ((i >> j) & 1);
            expected = 1;
            repeat (exponent) expected = (expected * 17) % Q;
            #1;
            if (i > 0 && x !== COEFF_W'(previous)) $fatal(1, "ROM changed before edge");
            @(negedge clk);
            if (x !== COEFF_W'(expected))
                $fatal(1, "ROM[%0d] got %0d expected %0d", i, x, expected);
            previous = expected;
        end
        $display("PASS zeta_rom: %0d synchronous reads", ZETA_N);
        $finish;
    end
endmodule
