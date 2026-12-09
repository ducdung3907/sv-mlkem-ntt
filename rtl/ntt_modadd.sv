module ntt_modadd
    import mlkem_pkg::*;
(
    input  logic [COEFF_W-1:0] a_i,
    input  logic [COEFF_W-1:0] b_i,
    output logic [COEFF_W-1:0] y_o
);
    logic [COEFF_W:0] sum;     

    always_comb begin
        sum = {1'b0, a_i} + {1'b0, b_i};
        y_o = (sum >= Q) ? COEFF_W'(sum - Q) : sum[COEFF_W-1:0];
    end
endmodule