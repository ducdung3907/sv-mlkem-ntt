module ntt_modsub
    import mlkem_pkg::*;
(
    input  logic [COEFF_W-1:0] a,
    input  logic [COEFF_W-1:0] b,
    output logic [COEFF_W-1:0] x
);
    logic [COEFF_W:0] diff;     
    logic [COEFF_W:0] wrapped;  

    assign diff    = {1'b0, a} - {1'b0, b};
    assign wrapped = diff + Q_EXT;
    assign x       = diff[COEFF_W] ? wrapped[COEFF_W-1:0] : diff[COEFF_W-1:0];
endmodule
