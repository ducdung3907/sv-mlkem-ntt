`timescale 1ns/1ps
// Test-only wiring for the current free-running generator. The registered
// memories and butterfly consume one address pair per cycle. The inverse
// uses the model's distributed normalization (one halving per layer).
module tb_ntt_datapath;
    import mlkem_pkg::*;
    localparam int WB = 1 + BF_LAT;
    logic clk = 0;
    logic rst_n, start, mode, valid, done, wr_en;
    logic host_en, host_we;
    logic [ADDR_W-1:0] addr_a, addr_b, host_addr;
    logic [ADDR_W-1:0] wa [0:WB-1], wb [0:WB-1];
    logic [WB-1:0] active;
    logic [COEFF_W-1:0] host_wdata, host_rdata, zeta;
    logic [ZETA_AW-1:0] zeta_idx;
    logic [COEFF_W-1:0] a, b, x, y, half_x, half_y;
    logic [COEFF_W-1:0] samples [0:N-1], forward [0:N-1];
    int writes;

    always #5 clk = ~clk;
    ntt_addr_gen gen (.clk(clk), .rst_n(rst_n), .start(start), .mode(mode),
                      .valid(valid), .addr_a(addr_a), .addr_b(addr_b),
                      .zeta_idx(zeta_idx), .done(done));
    ntt_zeta_rom rom (.clk(clk), .addr(zeta_idx), .x(zeta));
    ntt_coeff_ram ram (
        .clk(clk), .rd_en(valid), .rd_addr_a(addr_a), .rd_addr_b(addr_b),
        .rd_data_a(a), .rd_data_b(b), .wr_en(wr_en),
        .wr_addr_a(wa[WB-1]), .wr_addr_b(wb[WB-1]),
        .wr_data_a(mode ? half_x : x), .wr_data_b(mode ? half_y : y),
        .host_en(host_en), .host_we(host_we), .host_addr(host_addr),
        .host_wdata(host_wdata), .host_rdata(host_rdata)
    );
    ntt_butterfly bf (.clk(clk), .rst_n(rst_n), .mode(mode), .valid_in(active[0]),
                      .a(a), .b(b), .c(zeta), .valid_out(wr_en), .x(x), .y(y));
    ntt_div2 hx (.a(x), .x(half_x));
    ntt_div2 hy (.a(y), .x(half_y));

    always @(posedge clk) begin
        if (!rst_n) begin
            active <= '0;
            writes <= 0;
        end else begin
            active <= {active[WB-2:0], valid};
            wa[0] <= addr_a;
            wb[0] <= addr_b;
            for (int i = 1; i < WB; i++) begin
                wa[i] <= wa[i-1];
                wb[i] <= wb[i-1];
            end
            if (wr_en !== active[WB-1]) $fatal(1, "write enable misaligned at %0t", $time);
            if (start) writes <= 0;
            else if (wr_en) writes <= writes + 1;
            // A stage boundary may overlap only when all inputs are ready.
            if (valid) begin
                for (int i = 0; i < WB; i++)
                    if (active[i] && (addr_a == wa[i] || addr_a == wb[i] ||
                                      addr_b == wa[i] || addr_b == wb[i]))
                        $fatal(1, "read before writeback at %0t", $time);
            end
        end
    end

    task automatic transform(input bit gs);
        logic [COEFF_W-1:0] expected;
        host_en = 0;
        host_we = 0;
        mode = gs;
        start = 1;
        @(negedge clk);
        start = 0;
        repeat (896) @(negedge clk);
        if (done !== 1'b1) $fatal(1, "missing final issue");
        // One edge to capture the last read, then WB edges to commit it.
        repeat (WB+1) @(negedge clk);
        if (writes != 896 || active !== '0 || wr_en !== 0)
            $fatal(1, "GS=%b incomplete drain, writes=%0d", gs, writes);
        host_en = 1;
        for (int i = 0; i < N; i++) begin
            host_addr = ADDR_W'(i);
            @(negedge clk);
            expected = gs ? samples[i] : forward[i];
            if ($isunknown(expected) || host_rdata !== expected || int'(host_rdata) >= Q)
                $fatal(1, "GS=%b coeff[%0d] got %0d expected %0d", gs, i, host_rdata, expected);
        end
    endtask

    initial begin
        $readmemh("results/datapath/input.mem", samples);
        $readmemh("results/datapath/forward.mem", forward);
        rst_n = 0;
        start = 0;
        mode = 0;
        host_en = 0;
        host_we = 0;
        repeat (2) @(negedge clk);
        rst_n = 1;
        host_en = 1;
        host_we = 1;
        for (int i = 0; i < N; i++) begin
            host_addr = ADDR_W'(i);
            host_wdata = samples[i];
            @(negedge clk);
        end
        transform(0);
        transform(1);
        $display("PASS datapath: 256 forward coefficients and 256 inverse coefficients");
        $finish;
    end
endmodule
