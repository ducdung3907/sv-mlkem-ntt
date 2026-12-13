module ntt_div2
    import mlkem_pkg::*;
(
    input  logic [COEFF_W-1:0] a,
    output logic [COEFF_W-1:0] x
);
    always_comb begin
        x = (a[0] == 1'b0) ? a >> 1 : (a + Q) >> 1;
    end
endmodule