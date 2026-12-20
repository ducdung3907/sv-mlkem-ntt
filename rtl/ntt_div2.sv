module ntt_div2
    import mlkem_pkg::*;
(
    input  logic [COEFF_W-1:0] a,
    output logic [COEFF_W-1:0] x
);
    always_comb begin
        // For odd a, (a + Q) / 2 equals floor(a / 2) + (Q + 1) / 2.
        x = (a >> 1) + (a[0] ? INV2 : '0);
    end
endmodule
