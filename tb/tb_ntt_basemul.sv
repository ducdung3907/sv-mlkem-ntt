module tb_ntt_basemul;
    import mlkem_pkg::*;
    typedef logic [COEFF_W-1:0] coeff_t;
    logic clk = 0, rst_n = 0, valid_in = 0, ready_in, valid_out;
    coeff_t a0, a1, b0, b1, gamma, c0, c1;
    ntt_basemul dut (.*);
    always #5 clk = ~clk;

    // Drive on falling edges. Score registered outputs one tick after rising edges.
    localparam int LAT = 12;
    bit due [0:LAT];
    coeff_t exp0 [0:LAT], exp1 [0:LAT];
    int cycle, issued, checked, flushed, slot, last_accept, launches;
    bit holding;

    function automatic coeff_t random_coeff();
        return COEFF_W'($urandom_range(Q-1, 0));
    endfunction

    task automatic tick(input bit reset_now, input bit offer);
        int aa, ab, ba, bb, g, future;
        @(negedge clk);
        rst_n = !reset_now;
        if (!holding || reset_now) begin
            valid_in = offer && !reset_now;
            a0 = random_coeff(); a1 = random_coeff();
            b0 = random_coeff(); b1 = random_coeff();
            gamma = random_coeff();
            if (issued == 0) begin
                a0 = '0; a1 = '0; b0 = '0; b1 = '0; gamma = '0;
            end else if (issued == 1) begin
                a0 = COEFF_W'(Q-1); a1 = a0; b0 = a0; b1 = a0; gamma = a0;
            end
        end
        @(posedge clk);
        slot = cycle % (LAT+1);
        holding = valid_in && !ready_in;
        if (reset_now) begin
            for (int j=0; j<=LAT; j++) begin
                if (due[j]) flushed++;
                due[j] = 0;
            end
        end else begin
            if (dut.mul_valid_in) launches++;
            if (valid_in && ready_in) begin
                if (issued < 128 && cycle != 4*issued)
                    $fatal(1,"Wrong acceptance edge %0d for pair %0d",cycle,issued);
                if (issued > 0 && cycle-last_accept < 4) $fatal(1,"II below 4");
                last_accept = cycle;
                aa = int'(a0); ab = int'(a1); ba = int'(b0); bb = int'(b1);
                g = int'(gamma);
                future = (cycle + LAT) % (LAT+1);
                // Independent reference, reducing the inner product to fit int.
                exp0[future] = COEFF_W'((aa*ba + ((ab*bb)%Q)*g)%Q);
                exp1[future] = COEFF_W'((aa*bb + ab*ba)%Q);
                due[future] = 1;
                issued++;
            end
        end
        #1;
        if (valid_out !== due[slot]) $fatal(1,"Wrong valid_out at %0d",cycle);
        if (due[slot]) begin
            if (c0 !== exp0[slot] || c1 !== exp1[slot])
                $fatal(1,"At %0d expected %0d,%0d got %0d,%0d",
                       cycle,exp0[slot],exp1[slot],c0,c1);
            checked++;
        end
        due[slot] = 0;
        cycle++;
    endtask

    initial begin
        // First rising edge resets the DUT. First tick accepts at edge zero.
        repeat (509) tick(0,1);
        repeat (12) tick(0,0);
        if (issued!=128 || checked!=128 || launches!=512)
            $fatal(1,"Burst throughput failed");
        $display("PASS 128 pairs, 512 issues, last output at edge 520");
        repeat (17) tick(0,0);
        tick(0,1);
        repeat (24) tick(0,0);
        for (int k=0; k<40000; k++)
            tick((k%197)==0, $urandom_range(7)==0);
        repeat (24) tick(0,0);
        if (issued!=checked+flushed || checked<1000) $fatal(1,"Accounting failed");
        $display("PASS accepted=%0d checked=%0d reset-flushed=%0d",issued,checked,flushed);
        $finish;
    end
endmodule
