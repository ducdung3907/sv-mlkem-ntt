module ntt_modadd
    import mlkem_pkg::*;
(
    input  logic [COEFF_W-1:0] a,
    input  logic [COEFF_W-1:0] b,
    output logic [COEFF_W-1:0] x
);
    logic [COEFF_W:0] sum;     

    always_comb begin
        sum = {1'b0, a} + {1'b0, b};
        x = (sum >= Q_EXT) ? COEFF_W'(sum - Q_EXT) : sum[COEFF_W-1:0];
    end
endmodule
