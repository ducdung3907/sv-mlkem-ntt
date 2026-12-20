module ntt_coeff_ram
    import mlkem_pkg::*;
(
    input logic clk,

    input logic rd_en,
    input logic [ADDR_W-1:0] rd_addr_a,
    input logic [ADDR_W-1:0] rd_addr_b, //opposite parity to rd_addr_a

    input logic wr_en,
    input logic [ADDR_W-1:0] wr_addr_a,
    input logic [ADDR_W-1:0] wr_addr_b, //opposite parity to wr_addr_a
    input logic [COEFF_W-1:0] wr_data_a,
    input logic [COEFF_W-1:0] wr_data_b,

    input logic host_en,
    input logic host_we,
    input logic [ADDR_W-1:0] host_addr,
    input logic [COEFF_W-1:0] host_wdata,

    output logic [COEFF_W-1:0] rd_data_a,
    output logic [COEFF_W-1:0] rd_data_b,
    output logic [COEFF_W-1:0] host_rdata
);
    localparam int DEPTH = N / 2;             
    localparam int IDX_W = ADDR_W - 1;         

    logic [COEFF_W-1:0] mem_0 [0:DEPTH-1];
    logic [COEFF_W-1:0] mem_1 [0:DEPTH-1];

    logic rd_par_a, wr_par_a, h_par;
    logic [IDX_W-1:0] rd_idx_a, rd_idx_b, wr_idx_a, wr_idx_b, h_idx;

    assign rd_par_a = ^rd_addr_a;
    assign wr_par_a = ^wr_addr_a;
    assign h_par = ^host_addr;
    assign rd_idx_a = rd_addr_a[ADDR_W-1:1];
    assign rd_idx_b = rd_addr_b[ADDR_W-1:1];
    assign wr_idx_a = wr_addr_a[ADDR_W-1:1];
    assign wr_idx_b = wr_addr_b[ADDR_W-1:1];
    assign h_idx = host_addr[ADDR_W-1:1];

    logic [IDX_W-1:0] rd_idx_0, rd_idx_1;
    logic rd_go;
    logic [COEFF_W-1:0] q_0, q_1;
    logic swap_r, h_par_r;

    assign rd_idx_0 = host_en ? h_idx : (rd_par_a ? rd_idx_b : rd_idx_a);
    assign rd_idx_1 = host_en ? h_idx : (rd_par_a ? rd_idx_a : rd_idx_b);
    assign rd_go = rd_en | (host_en & ~host_we);

    always_ff @(posedge clk) begin
        if (rd_go) begin
            q_0 <= mem_0[rd_idx_0];
            q_1 <= mem_1[rd_idx_1];
            swap_r  <= rd_par_a;            
            h_par_r <= h_par;
        end
    end

    assign rd_data_a = swap_r ? q_1 : q_0;
    assign rd_data_b = swap_r ? q_0 : q_1;
    assign host_rdata = h_par_r ? q_1 : q_0;

    always_ff @(posedge clk) begin
        if (host_en && host_we && !h_par)
            mem_0[h_idx] <= host_wdata;
        else if (wr_en)
            mem_0[wr_par_a ? wr_idx_b : wr_idx_a] <= wr_par_a ? wr_data_b : wr_data_a;
    end

    always_ff @(posedge clk) begin
        if (host_en && host_we && h_par)
            mem_1[h_idx] <= host_wdata;
        else if (wr_en)
            mem_1[wr_par_a ? wr_idx_a : wr_idx_b] <= wr_par_a ? wr_data_a : wr_data_b;
    end
endmodule
