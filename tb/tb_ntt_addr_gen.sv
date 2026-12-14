`timescale 1ns/1ps
module tb_ntt_addr_gen;
    import mlkem_pkg::*;
    logic clk = 0;
    logic rst_n, start, mode, valid, done;
    logic [ADDR_W-1:0] addr_a, addr_b;
    logic [COEFF_W-1:0] zeta_idx;

    always #5 clk = ~clk;
    ntt_addr_gen dut (.*);

    task automatic check_idle;
        if ({valid, done} !== 2'b00) $fatal(1, "expected idle at %0t", $time);
    endtask

    task automatic run_trace(input bit gs, input string path);
        int fd, stage, index, a, b, z;
        fd = $fopen(path, "r");
        if (fd == 0) $fatal(1, "cannot open %s", path);
        start = 1;
        mode = gs;
        @(negedge clk);
        check_idle();
        start = 0;
        mode = !gs;  // Only the launch edge may choose the mode.
        for (int n = 0; n < 896; n++) begin
            start = (n == 200); // ignore requests while busy
            @(negedge clk);
            if ($fscanf(fd, "%d %d %d %d %d", stage, index, a, b, z) != 5)
                $fatal(1, "bad trace row %0d", n);
            if (stage != n/128 || index != n%128 || valid !== 1'b1 ||
                done !== (n == 895) || addr_a !== ADDR_W'(a) ||
                addr_b !== ADDR_W'(b) || zeta_idx !== COEFF_W'(z) ||
                ((^addr_a) ^ (^addr_b)) !== 1'b1)
                $fatal(1, "GS=%b stage=%0d index=%0d got (%0d,%0d,%0d) valid=%b done=%b expected (%0d,%0d,%0d)",
                       gs, stage, index, addr_a, addr_b, zeta_idx, valid, done, a, b, z);
        end
        $fclose(fd);
        @(negedge clk);
        check_idle();
    endtask

    initial begin
        rst_n = 0;
        start = 0;
        mode = 0;
        @(negedge clk);
        check_idle();
        rst_n = 1;
        start = 1;
        @(negedge clk);
        start = 0;
        repeat (17) @(negedge clk);
        if (valid !== 1'b1) $fatal(1, "expected active generator before reset");
        rst_n = 0;
        @(negedge clk);
        check_idle();
        rst_n = 1;
        run_trace(0, "results/addr_gen/ct.txt");
        run_trace(1, "results/addr_gen/gs.txt");
        $display("PASS addr_gen: 896 CT + 896 GS tuples, reset and busy start");
        $finish;
    end
endmodule
