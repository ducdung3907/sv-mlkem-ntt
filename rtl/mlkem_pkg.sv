package mlkem_pkg;
    localparam int Q       = 3329;
    localparam int N       = 256;
    localparam int COEFF_W = 12;
    localparam int ADDR_W  = 8;
    localparam int MU      = 5039;
    localparam int K       = 24;
    localparam logic [COEFF_W:0]   Q_EXT = (COEFF_W+1)'(Q);
    localparam logic [COEFF_W-1:0] INV2  = COEFF_W'((Q + 1) / 2);
    localparam int MUL_LAT = 4;   
    localparam int BF_LAT  = MUL_LAT + 2;
    localparam logic MODE_CT = 1'b0;
    localparam logic MODE_GS = 1'b1;
    localparam int ZETA_N  = 128;   
    localparam int ZETA_AW = 7;    
endpackage
