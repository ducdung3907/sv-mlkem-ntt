module ntt_core
    import mlkem_pkg::*;
(
    input  logic               clk,
    input  logic               rst_n,

    input  logic               start,
    input  logic               mode,
    output logic               busy,
    output logic               done,

    input  logic               host_en,
    input  logic               host_we,
    input  logic [ADDR_W-1:0]  host_addr,
    input  logic [COEFF_W-1:0] host_wdata,
    output logic [COEFF_W-1:0] host_rdata
);
    logic gen_start, gen_valid, gen_done;
    logic [ADDR_W-1:0] addr_a, addr_b;
    logic [ZETA_AW-1:0] zeta_idx;

    ntt_addr_gen u_addr_gen (
        .clk(clk),.rst_n(rst_n),.start(gen_start),
        .mode(mode),.valid(gen_valid),.addr_a(addr_a),
        .addr_b(addr_b),.zeta_idx(zeta_idx),.done(gen_done)
    );

    logic [COEFF_W-1:0] zeta;
    localparam int WB = 1 + BF_LAT;
    logic mode_r;
    logic [WB-1:0] last_wr_d;
    logic [ADDR_W-1:0] wa [0:WB-1];
    logic [ADDR_W-1:0] wb [0:WB-1];
    logic bf_valid_in, bf_valid_out;
    logic [COEFF_W-1:0] rd_data_a, rd_data_b;
    logic [COEFF_W-1:0] bf_x, bf_y;
    logic [COEFF_W-1:0] div2_x, div2_y;
    logic [COEFF_W-1:0] wr_data_a, wr_data_b;

    assign gen_start = start && !busy;

    ntt_zeta_rom u_zeta_rom (
        .clk(clk),.addr(zeta_idx),
        .x(zeta)
    );

    ntt_butterfly u_butterfly (
        .clk(clk), .rst_n(rst_n),
        .valid_in(bf_valid_in), .valid_out(bf_valid_out),
        .mode(mode_r), .a(rd_data_a), .b(rd_data_b), .c(zeta),
        .x(bf_x), .y(bf_y)
    );

    ntt_div2 u_div2_x (.a(bf_x), .x(div2_x));
    ntt_div2 u_div2_y (.a(bf_y), .x(div2_y));

    assign wr_data_a = mode_r ? div2_x : bf_x;
    assign wr_data_b = mode_r ? div2_y : bf_y;

    always_ff @(posedge clk) begin : u_addr_delay
        if (!rst_n)
            bf_valid_in <= 1'b0;
        else
            bf_valid_in <= gen_valid;

        wa[0] <= addr_a;
        wb[0] <= addr_b;
        for (int i = 1; i < WB; i++) begin
            wa[i] <= wa[i-1];
            wb[i] <= wb[i-1];
        end
    end 

    ntt_coeff_ram u_coeff_ram (
        .clk(clk),
        .host_en(host_en && !busy), .host_we(host_we && !busy),
        .host_addr(host_addr), .host_wdata(host_wdata),
        .host_rdata(host_rdata),
        .rd_en(gen_valid),
        .rd_addr_a(addr_a), .rd_addr_b(addr_b),
        .rd_data_a(rd_data_a), .rd_data_b(rd_data_b),
        .wr_en(bf_valid_out),
        .wr_addr_a(wa[WB-1]), .wr_addr_b(wb[WB-1]),
        .wr_data_a(wr_data_a), .wr_data_b(wr_data_b)
    );

    always_ff @(posedge clk) begin : u_control
        if (!rst_n) begin
            mode_r    <= MODE_CT;
            busy      <= 1'b0;
            done      <= 1'b0;
            last_wr_d <= '0;
        end else begin
            done <= last_wr_d[WB-1];
            last_wr_d[0] <= gen_done;
            for (int i = 1; i < WB; i++)
                last_wr_d[i] <= last_wr_d[i-1];

            if (gen_start) begin
                mode_r <= mode;
                busy   <= 1'b1;
            end else if (last_wr_d[WB-1]) begin
                busy <= 1'b0;
            end
        end
    end
endmodule
