module ntt_butterfly 
    import mlkem_pkg::*;
(
    input  logic clk,
    input  logic rst_n,

    input logic valid_in,
    input logic mode,
    input logic [COEFF_W-1:0] a,
    input logic [COEFF_W-1:0] b,
    input logic [COEFF_W-1:0] c,

    output logic valid_out,
    output logic [COEFF_W-1:0] x,
    output logic [COEFF_W-1:0] y
);
    //non-pipelined 
    /*
    logic [COEFF_W-1:0] bc;
    logic [COEFF_W-1:0] b_sub_a;
    logic [COEFF_W-1:0] x_ct, y_ct;
    logic [COEFF_W-1:0] x_gs, y_gs;


    ntt_modmul u_modmul (.a(b),.b(c),.x(bc));
    ntt_modadd u_modadd_ct (.a(a),.b(bc),.x(x_ct));
    ntt_modsub u_modsub_ct (.a(a),.b(bc),.x(y_ct));

    ntt_modadd u_modadd_gs (.a(a),.b(b),.x(x_gs));
    ntt_modsub u_modsub_gs (.a(b),.b(a),.x(b_sub_a));
    ntt_modmul u_modmul_gs (.a(c),.b(b_sub_a),.x(y_gs));

    always_ff @(posedge clk) begin
        if(!rst_n) begin
            valid_out <= 1'b0;
        end else if (valid_in) begin
            valid_out <= 1'b1;
            x <= (mode == MODE_CT) ? x_ct : x_gs;
            y <= (mode == MODE_CT) ? y_ct : y_gs;
        end else begin
            valid_out <= 1'b0;
        end
    end
    */
    //pipelined version
    logic [COEFF_W-1:0] sum, diff, m_op, keep;

    ntt_modadd u_sum (.a(a),.b(b),.x(sum));
    ntt_modsub u_diff (.a(b),.b(a),.x(diff));

    assign m_op = (mode == MODE_GS) ? diff : b;
    assign keep = (mode == MODE_GS) ? sum : a;

    logic [COEFF_W-1:0] m_op_p, c_p;
    logic valid_p;

    always_ff @(posedge clk) begin
        m_op_p <= m_op;
        c_p <= c;
    end

    always_ff @(posedge clk) begin
        if(!rst_n) begin
            valid_p <= 1'b0;
        end else begin
            valid_p <= valid_in;
        end
    end

    logic [COEFF_W-1:0] t;
    logic valid_t;

    ntt_modmul u_mul (
        .clk(clk),.rst_n(rst_n),.valid_in(valid_p),
        .a(m_op_p),.b(c_p),
        .valid_out(valid_t),.x(t)
    );

    logic [COEFF_W-1:0] keep_d [0:MUL_LAT];
    logic mode_d [0:MUL_LAT];

    always_ff @(posedge clk) begin
        keep_d[0] <= keep;
        mode_d[0] <= mode;
        for (int i = 1; i <= MUL_LAT; i++) begin
            keep_d[i] <= keep_d[i-1];
            mode_d[i] <= mode_d[i-1];
        end
    end

    logic [COEFF_W-1:0] keep_a;
    logic mode_a;
    assign keep_a = keep_d[MUL_LAT];
    assign mode_a = mode_d[MUL_LAT];

    logic [COEFF_W-1:0] x_ct, y_ct;
    ntt_modadd u_add_ct (.a(keep_a), .b(t), .x(x_ct));   
    ntt_modsub u_sub_ct (.a(keep_a), .b(t), .x(y_ct));  

    always_ff @(posedge clk) begin
        x <= (mode_a == MODE_GS) ? keep_a : x_ct;
        y <= (mode_a == MODE_GS) ? t      : y_ct;
    end

    always_ff @(posedge clk) begin
        if (!rst_n) valid_out <= 1'b0;
        else        valid_out <= valid_t;
    end
endmodule
