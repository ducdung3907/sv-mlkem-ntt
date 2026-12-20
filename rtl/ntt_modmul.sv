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

    logic [PW-1:0]      prod_s1;
    logic [PW-1:0]      prod_s2;
    logic [COEFF_W-1:0] qest_s2;
    logic [COEFF_W:0]   r_s3;          
    logic [PW+MW-1:0]   pm;             
    logic [PW-1:0]      qq;            
    logic v1, v2, v3;

    assign pm = (PW+MW)'(prod_s1) * (PW+MW)'(MU_C);
    assign qq = PW'(qest_s2) * PW'(Q_EXT);

    always_ff @(posedge clk) begin
        prod_s1 <= a * b;
        prod_s2 <= prod_s1;                     
        qest_s2 <= COEFF_W'(pm >> K);
        r_s3    <= (COEFF_W+1)'(prod_s2 - qq);
        x       <= (r_s3 >= Q_EXT) ? COEFF_W'(r_s3 - Q_EXT) : r_s3[COEFF_W-1:0];
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            v1 <= 1'b0; v2 <= 1'b0; v3 <= 1'b0; valid_out <= 1'b0;
        end else begin
            v1 <= valid_in; v2 <= v1; v3 <= v2; valid_out <= v3;
        end
    end
endmodule
