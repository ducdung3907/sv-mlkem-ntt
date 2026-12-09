`timescale 1ns/1ps
module tb_ntt_modadd;
    import mlkem_pkg::*;

    logic [COEFF_W-1:0] a_i, b_i, y_o;
    int errors = 0;

    ntt_modadd uut (.a_i(a_i), .b_i(b_i), .y_o(y_o));

    task automatic check(input int a, input int b);
        int expected;
        a_i = a; b_i = b; #1;
        expected = (a + b) % Q;
        if (y_o !== expected[COEFF_W-1:0]) begin
            if (errors < 10)
                $display("FAIL a=%0d b=%0d y=%0d expected=%0d", a, b, y_o, expected);
            errors++;
        end
    endtask

    initial begin
        for (int a = 0; a < Q; a++)
            for (int b = 0; b < Q; b++)
                check(a, b);

        if (errors == 0) $display("PASS: ntt_modadd, all %0d pairs", Q*Q);
        else             $display("FAIL: ntt_modadd, %0d errors", errors);
        $finish;
    end
endmodule