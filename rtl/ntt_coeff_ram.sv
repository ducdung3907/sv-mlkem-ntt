module coeff_ram 
    import mlkem_pkg::*;
(
    //clk_i, rd_en_i, rd_addr_a_i[7:0], rd_addr_b_i[7:0], wr_en_i, wr_addr_a_i[7:0], wr_addr_b_i[7:0], wr_data_a_i[11:0], wr_data_b_i[11:0], plus a one-coefficient host port: host_en_i, host_we_i, host_addr_i[7:0], host_wdata_i[11:0]
    input logic clk,

    input logic rd_en,
    input logic [ADDR_W-1:0] rd_addr_a,
    input logic [ADDR_W-1:0] rd_addr_b,

    input logic wr_en,
    input logic [ADDR_W-1:0] wr_addr_a,
    input logic [ADDR_W-1:0] wr_addr_b,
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
    logic [COEFF_W-1:0] mem_a [0:ADDR_W-1];
    logic [COEFF_W-1:0] mem_b [0:ADDR_W-1];

    

endmodule