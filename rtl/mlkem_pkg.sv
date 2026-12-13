package mlkem_pkg;
    localparam int Q       = 3329;
    localparam int N       = 256;
    localparam int COEFF_W = 12;
    localparam int ADDR_W  = 8;
    localparam int MU      = 5039;
    localparam int K       = 24;
    localparam int INV2    = 1665;
    localparam int MUL_LAT = 4;   
    localparam int BF_LAT  = MUL_LAT + 2;
    localparam int MODE_CT = 0;
    localparam int MODE_GS = 1;
    localparam int ZETA_N  = 128;   
    localparam int ZETA_AW = 7;    
endpackage