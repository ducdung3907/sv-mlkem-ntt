module ntt_addr_gen
    import mlkem_pkg::*;
(
    input  logic               clk,
    input  logic               rst_n,
    input  logic               start,
    input  logic               mode,

    output logic               valid,
    output logic [ADDR_W-1:0]  addr_a,
    output logic [ADDR_W-1:0]  addr_b,
    output logic [COEFF_W-1:0] zeta_idx,
    output logic               done
);

    typedef enum logic [1:0] {
        IDLE,
        GEN_ADDR_CT,
        GEN_ADDR_GS
    } state_t;

    localparam logic [9:0] LAST_COUNT = 10'd895;

    state_t state;
    logic [9:0] count;
    logic [2:0] layer, k;
    logic [ZETA_AW-1:0] t_raw;
    logic [ADDR_W-1:0] t_ext, stride, mask;
    logic [ADDR_W-1:0] addr_a_next, addr_b_next;
    logic [ZETA_AW-1:0] zeta_idx_next;
    logic inverse, last_tuple;

    assign inverse = (state == GEN_ADDR_GS);
    assign last_tuple = inverse ? (count == 10'd0) : (count == LAST_COUNT);
    assign {layer, t_raw} = count;
    assign k = 3'd7 - layer;

    always_comb begin
        t_ext = {1'b0, (inverse ? ~t_raw : t_raw)};
        stride = 8'd1 << k;
        mask = stride - 8'd1;

        addr_a_next = ((t_ext & ~mask) << 1) | (t_ext & mask);
        addr_b_next = addr_a_next | stride;

        zeta_idx_next = ZETA_AW'({1'b1, t_raw} >> k);
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state    <= IDLE;
            count    <= '0;
            valid    <= 1'b0;
            addr_a   <= '0;
            addr_b   <= '0;
            zeta_idx <= '0;
            done     <= 1'b0;
        end else begin
            valid <= 1'b0;
            done  <= 1'b0;

            case (state)
                IDLE: begin
                    if (start) begin
                        state <= mode ? GEN_ADDR_GS : GEN_ADDR_CT;
                        count <= mode ? LAST_COUNT : 10'd0;
                    end
                end

                GEN_ADDR_CT, GEN_ADDR_GS: begin
                    valid    <= 1'b1;
                    addr_a   <= addr_a_next;
                    addr_b   <= addr_b_next;
                    zeta_idx <= COEFF_W'(zeta_idx_next);

                    if (last_tuple) begin
                        done  <= 1'b1;
                        state <= IDLE;
                    end else begin
                        count <= inverse ? count - 10'd1 : count + 10'd1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
