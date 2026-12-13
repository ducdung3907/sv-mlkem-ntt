module modmul_timing_top
    import mlkem_pkg::*;
(
    input  logic               clk,
    input  logic               rst_n,
    input  logic [COEFF_W-1:0] a,
    input  logic [COEFF_W-1:0] b,
    input  logic               valid_in,
    output logic [COEFF_W-1:0] x,
    output logic               valid_out
);
    logic [COEFF_W-1:0] a_r, b_r;
    logic               v_r;

    always_ff @(posedge clk) begin
        a_r <= a;
        b_r <= b;
        v_r <= valid_in;
    end

    ntt_modmul u_dut (.clk, .rst_n, .a(a_r), .b(b_r), .valid_in(v_r), .x, .valid_out);
endmodule