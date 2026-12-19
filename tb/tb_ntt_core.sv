`timescale 1ns/1ps
module tb_ntt_core;
    import mlkem_pkg::*;

    localparam int WB = 1 + BF_LAT;
    localparam int MAX_CYCLES = 920;

    logic clk = 0;
    logic rst_n, start, mode, busy, done;
    logic host_en, host_we;
    logic [ADDR_W-1:0]  host_addr;
    logic [COEFF_W-1:0] host_wdata, host_rdata;
    logic [COEFF_W-1:0] samples [0:N-1], forward [0:N-1];

    always #5 clk = ~clk;

    ntt_core dut (
        .clk(clk), .rst_n(rst_n),
        .start(start), .mode(mode), .busy(busy), .done(done),
        .host_en(host_en), .host_we(host_we),
        .host_addr(host_addr), .host_wdata(host_wdata),
        .host_rdata(host_rdata)
    );

    task automatic write_poly(input bit use_forward);
        host_en = 1'b1;
        host_we = 1'b1;
        for (int i = 0; i < N; i++) begin
            host_addr  = ADDR_W'(i);
            host_wdata = use_forward ? forward[i] : samples[i];
            @(negedge clk);
        end
        host_en = 1'b0;
        host_we = 1'b0;
    endtask

    task automatic check_poly(input bit expect_forward, input string label);
        logic [COEFF_W-1:0] expected;
        host_en = 1'b1;
        host_we = 1'b0;
        for (int i = 0; i < N; i++) begin
            host_addr = ADDR_W'(i);
            @(negedge clk);
            expected = expect_forward ? forward[i] : samples[i];
            if ($isunknown(expected) || host_rdata !== expected || int'(host_rdata) >= Q)
                $fatal(1, "%s coeff[%0d] got %0d expected %0d", label, i, host_rdata, expected);
        end
        host_en = 1'b0;
    endtask

    // Start a transform and optionally inject mid-run mode flips, extra starts,
    // and host read/write interference (all of which must be ignored while busy).
    task automatic run_transform(input bit gs, input bit inject_noise, input string label);
        int cycles;
        int done_count;

        host_en = 1'b0;
        host_we = 1'b0;
        mode    = gs;
        start   = 1'b1;
        @(negedge clk);
        start   = 1'b0;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(1, "%s: expected busy=1 done=0 after start, got busy=%b done=%b",
                   label, busy, done);

        cycles     = 1;
        done_count = 0;
        while (cycles < MAX_CYCLES && done_count == 0) begin
            if (inject_noise) begin
                mode       = (cycles > 50) ? !gs : gs;
                start      = (cycles == 200 || cycles == 895);
                host_en    = (cycles >= 10 && cycles <= 15) || (cycles >= 400 && cycles <= 410) ||
                             (cycles >= 896 && cycles <= 903);
                host_we    = (cycles >= 400 && cycles <= 410) || (cycles >= 896 && cycles <= 903);
                host_addr  = ADDR_W'(cycles & 8'hff);
                host_wdata = COEFF_W'(12'h555);
            end else begin
                host_en = 1'b0;
                host_we = 1'b0;
                start   = 1'b0;
            end

            if (done === 1'b1) begin
                done_count++;
                if (busy !== 1'b0)
                    $fatal(1, "%s: expected busy=0 when done=1 at cycle %0d", label, cycles);
            end else begin
                @(negedge clk);
                cycles++;
            end
        end

        host_en = 1'b0;
        host_we = 1'b0;
        start   = 1'b0;

        if (done_count != 1)
            $fatal(1, "%s: timed out waiting for done after %0d cycles", label, cycles);

        // Immediately read coeff[0] on the very next edge after done to catch
        // premature done (before final writeback commits to RAM).
        // Expected latency: 1 (IDLE->GEN) + 896 (issues) + WB (read+bf) + 1 (commit/done).
        if (cycles !== (896 + WB + 2))
            $fatal(1, "%s: unexpected latency %0d cycles (expected %0d)",
                   label, cycles, 896 + WB + 2);

        check_poly(!gs, label);

        // Verify done was only a 1-cycle pulse.
        if (done !== 1'b0 || busy !== 1'b0)
            $fatal(1, "%s: expected idle after done, got busy=%b done=%b", label, busy, done);
    endtask

    initial begin
        $readmemh("results/datapath/input.mem", samples);
        $readmemh("results/datapath/forward.mem", forward);

        rst_n   = 1'b0;
        start   = 1'b0;
        mode    = 1'b0;
        host_en = 1'b0;
        host_we = 1'b0;
        host_addr  = '0;
        host_wdata = '0;
        repeat (2) @(negedge clk);
        if (busy !== 1'b0 || done !== 1'b0)
            $fatal(1, "expected idle during reset");
        rst_n = 1'b1;
        @(negedge clk);

        // 1. Clean forward + inverse round-trip
        write_poly(1'b0);
        run_transform(1'b0, 1'b0, "CT clean");
        run_transform(1'b1, 1'b0, "GS clean");

        // 2. Forward + inverse with mid-run mode flips, extra starts, and host interference
        write_poly(1'b0);
        run_transform(1'b0, 1'b1, "CT noisy");
        run_transform(1'b1, 1'b1, "GS noisy");

        // 3. Reset mid-transform: must clear busy/done and emit no stale done afterward
        write_poly(1'b0);
        mode  = 1'b0;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        repeat (25) @(negedge clk);
        if (busy !== 1'b1)
            $fatal(1, "expected busy=1 before mid-run reset");
        rst_n = 1'b0;
        @(negedge clk);
        if (busy !== 1'b0 || done !== 1'b0)
            $fatal(1, "expected busy=0 done=0 right after reset");
        rst_n = 1'b1;
        repeat (WB + 5) begin
            @(negedge clk);
            if (busy !== 1'b0 || done !== 1'b0)
                $fatal(1, "stale busy=%b done=%b after reset", busy, done);
        end

        // 4. Fresh transform after mid-run reset must still match golden vectors
        write_poly(1'b0);
        run_transform(1'b0, 1'b0, "CT post-reset");
        run_transform(1'b1, 1'b0, "GS post-reset");

        $display("PASS core: CT/GS round-trip, noise rejection, host gating, mid-run reset");
        $finish;
    end
endmodule
