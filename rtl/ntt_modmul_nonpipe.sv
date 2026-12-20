module ntt_modmul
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
    localparam int PW = 2*COEFF_W;
    localparam int MW = 13;
    localparam logic [MW-1:0] MU_C = MW'(MU);

    logic [PW-1:0]       prod;
    logic [PW+MW-1:0]    pm;            
    logic [COEFF_W-1:0]  q_est;
    logic [PW-1:0]       qq;
    logic [COEFF_W:0]    r;             
    logic [COEFF_W-1:0]  res;

    assign prod  = a * b;
    assign pm    = (PW+MW)'(prod) * (PW+MW)'(MU_C);
    assign q_est = COEFF_W'(pm >> K);
    assign qq    = PW'(q_est) * PW'(Q_EXT);
    assign r     = (COEFF_W+1)'(prod - qq);
    assign res   = (r >= Q_EXT) ? COEFF_W'(r - Q_EXT) : r[COEFF_W-1:0];

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            x         <= '0;
            valid_out <= 1'b0;
        end else begin
            valid_out <= valid_in;
            if (valid_in) x <= res;
        end
    end
endmodule
