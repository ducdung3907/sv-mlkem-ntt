module ntt_basemul
    import mlkem_pkg::*;
(
    input  logic clk,
    input  logic rst_n,
    input  logic valid_in,
    output logic ready_in,
    input  logic [COEFF_W-1:0] a0, a1, b0, b1, gamma,
    output logic valid_out,
    output logic [COEFF_W-1:0] c0, c1
);
    // One multiplier, one new pair every four clocks. All inputs are in [0,Q).
    // If accepted at edge t, valid_out and c0/c1 update just after edge t+12.
    // The consumer samples them on the next edge. No output backpressure.
    // The multiplier must return products exactly four edges after issue.
    if (MUL_LAT != 4) begin : g_bad_latency
        initial $fatal(1, "ntt_basemul requires MUL_LAT=4");
    end

    typedef logic [COEFF_W-1:0] coeff_t;
    localparam logic [1:0] P1 = 2'd0, P0 = 2'd1, P2 = 2'd2, P3 = 2'd3;

    logic [1:0] phase;
    logic accept, pair_valid, feedback_valid, result_valid;
    logic mul_valid_in, mul_valid_out;
    coeff_t mul_a, mul_b, mul_x;
    coeff_t a0_r, b0_r, sum_a, sum_b, sum_a_r, sum_b_r;
    coeff_t gamma_r, gamma_prev;
    coeff_t p1_r, p0_r, diff, diff_r, cross_term;
    coeff_t p0_saved, cross_saved, final_sum, c0_next, c1_next;

    assign ready_in = rst_n && (phase == P1);
    assign accept = ready_in && valid_in;

    ntt_modadd u_sum_a (.a(a0), .b(a1), .x(sum_a));
    ntt_modadd u_sum_b (.a(b0), .b(b1), .x(sum_b));

    // At t+6 mul_x is P2. Split the two subtractions across t+6 and t+7.
    ntt_modsub u_diff  (.a(mul_x),    .b(p0_r),  .x(diff));
    ntt_modsub u_cross (.a(diff_r),   .b(p1_r),  .x(cross_term));
    // At t+11 mul_x is P3.
    ntt_modadd u_final (.a(p0_saved), .b(mul_x), .x(final_sum));

    // Phase 3 belongs to the previous pair, even when this slot is empty.
    always_comb begin
        mul_a = '0;
        mul_b = '0;
        mul_valid_in = 1'b0;
        case (phase)
            P1: begin
                mul_a = a1;
                mul_b = b1;
                mul_valid_in = accept;
            end
            P0: begin
                mul_a = a0_r;
                mul_b = b0_r;
                mul_valid_in = pair_valid;
            end
            P2: begin
                mul_a = sum_a_r;
                mul_b = sum_b_r;
                mul_valid_in = pair_valid;
            end
            P3: begin
                mul_a = p1_r;
                mul_b = gamma_prev;
                mul_valid_in = feedback_valid;
            end
            default: mul_valid_in = 1'b0;
        endcase
    end

    ntt_modmul u_modmul (
        .clk(clk), .rst_n(rst_n),
        .a(mul_a), .b(mul_b), .valid_in(mul_valid_in),
        .x(mul_x), .valid_out(mul_valid_out)
    );

    // Never pause the phase counter on a bubble. Products are still returning.
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            phase          <= P1;
            pair_valid     <= 1'b0;
            feedback_valid <= 1'b0;
            a0_r           <= '0;
            b0_r           <= '0;
            sum_a_r        <= '0;
            sum_b_r        <= '0;
            gamma_r        <= '0;
            gamma_prev     <= '0;
        end else begin
            phase <= phase + 2'd1;
            if (phase == P1) begin
                pair_valid     <= accept;
                feedback_valid <= mul_valid_out;
                gamma_prev     <= gamma_r;
                if (accept) begin
                    a0_r    <= a0;
                    b0_r    <= b0;
                    sum_a_r <= sum_a;
                    sum_b_r <= sum_b;
                    gamma_r <= gamma;
                end
            end
        end
    end

    // Four-stage multiplier means issue and return use the same phase.
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            p1_r         <= '0;
            p0_r         <= '0;
            diff_r       <= '0;
            p0_saved     <= '0;
            cross_saved  <= '0;
            c0_next      <= '0;
            c1_next      <= '0;
            result_valid <= 1'b0;
            valid_out    <= 1'b0;
            c0           <= '0;
            c1           <= '0;
        end else begin
            result_valid <= (phase == P3) && mul_valid_out;
            valid_out    <= result_valid;
            if (result_valid) begin
                c0 <= c0_next;
                c1 <= c1_next;
            end

            if (mul_valid_out) begin
                case (phase)
                    P1: p1_r   <= mul_x;  // t+4
                    P0: p0_r   <= mul_x;  // t+5
                    P2: diff_r <= diff;   // t+6
                    P3: begin             // t+11, reads the old saved pair
                        c0_next <= final_sum;
                        c1_next <= cross_saved;
                    end
                    default: ;
                endcase
            end

            // t+7: launch P3 and save its matching P0 and cross term.
            // Nonblocking assignments allow the previous pair to retire here too.
            if ((phase == P3) && feedback_valid) begin
                p0_saved    <= p0_r;
                cross_saved <= cross_term;
            end
        end
    end
endmodule
