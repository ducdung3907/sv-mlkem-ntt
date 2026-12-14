`timescale 1ns/1ps
module tb_ntt_coeff_ram;
    import mlkem_pkg::*;
    logic clk = 0;
    logic rd_en, wr_en, host_en, host_we;
    logic [ADDR_W-1:0] rd_addr_a, rd_addr_b, wr_addr_a, wr_addr_b, host_addr;
    logic [COEFF_W-1:0] wr_data_a, wr_data_b, rd_data_a, rd_data_b;
    logic [COEFF_W-1:0] host_wdata, host_rdata;
    logic [COEFF_W-1:0] shadow [0:N-1];
    logic [2*COEFF_W-1:0] held;

    always #5 clk = ~clk;
    ntt_coeff_ram dut (.*);

    initial begin
        host_en = 1;
        host_we = 1;
        rd_en = 0;
        wr_en = 0;
        for (int i = 0; i < N; i++) begin
            host_addr = ADDR_W'(i);
            host_wdata = COEFF_W'((31*i + 17) % Q);
            shadow[i] = host_wdata;
            @(negedge clk);
        end
        host_en = 0;
        host_we = 0;
        rd_en = 1;
        wr_en = 1;
        // Exercise every one-bit distance in both operand orders. Write
        // another disjoint pair so the test requires no collision policy.
        for (int bit_index = 0; bit_index < ADDR_W; bit_index++) begin
            for (int i = 0; i < N; i++) begin
                rd_addr_a = ADDR_W'(i);
                rd_addr_b = rd_addr_a ^ (8'd1 << bit_index);
                wr_addr_a = ~rd_addr_a;
                wr_addr_b = ~rd_addr_b;
                wr_data_a = COEFF_W'($urandom_range(Q-1));
                wr_data_b = COEFF_W'($urandom_range(Q-1));
                @(negedge clk);
                if (rd_data_a !== shadow[rd_addr_a] || rd_data_b !== shadow[rd_addr_b])
                    $fatal(1, "RAM read (%0d,%0d) got (%0d,%0d) expected (%0d,%0d)",
                           rd_addr_a, rd_addr_b, rd_data_a, rd_data_b,
                           shadow[rd_addr_a], shadow[rd_addr_b]);
                shadow[wr_addr_a] = wr_data_a;
                shadow[wr_addr_b] = wr_data_b;
            end
        end
        held = {rd_data_a, rd_data_b};
        rd_en = 0;
        wr_en = 0;
        rd_addr_a = 0;
        rd_addr_b = 1;
        @(negedge clk);
        if ({rd_data_a,rd_data_b} !== held) $fatal(1, "disabled read changed output");
        host_en = 1;
        for (int i = 0; i < N; i++) begin
            host_addr = ADDR_W'(i);
            @(negedge clk);
            if (host_rdata !== shadow[i]) $fatal(1, "host read mismatch at %0d", i);
        end
        $display("PASS coeff_ram: %0d concurrent pairs and host readback", N*ADDR_W);
        $finish;
    end
endmodule
