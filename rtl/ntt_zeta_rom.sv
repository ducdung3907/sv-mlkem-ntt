module ntt_zeta_rom
    import mlkem_pkg::*;
(
    input  logic clk,
    input  logic [ZETA_AW-1:0] addr,
    output logic [COEFF_W-1:0] x
);
    logic [COEFF_W-1:0] mem [0:ZETA_N-1];

    initial $readmemh("vectors/zetas.mem", mem);

    always_ff @(posedge clk) x <= mem[addr];
endmodule
