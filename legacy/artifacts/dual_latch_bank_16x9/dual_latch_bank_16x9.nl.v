module dual_latch_bank_16x9 (a_wen,
    b_wen,
    clk,
    a_raddr,
    a_rdata,
    a_waddr,
    a_wdata,
    b_raddr,
    b_rdata,
    b_waddr,
    b_wdata);
 input a_wen;
 input b_wen;
 input clk;
 input [3:0] a_raddr;
 output [8:0] a_rdata;
 input [3:0] a_waddr;
 input [8:0] a_wdata;
 input [3:0] b_raddr;
 output [8:0] b_rdata;
 input [3:0] b_waddr;
 input [8:0] b_wdata;

 wire \u_bank_a.blk_en[0] ;
 wire \u_bank_a.blk_en[1] ;
 wire \u_bank_a.blk_en[2] ;
 wire \u_bank_a.blk_en[3] ;
 wire \u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ;
 wire \u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ;
 wire \u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ;
 wire \u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ;
 wire \u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ;
 wire \u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ;
 wire \u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ;
 wire \u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ;
 wire \u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ;
 wire \u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ;
 wire \u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ;
 wire \u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ;
 wire \u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ;
 wire \u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ;
 wire \u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ;
 wire \u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ;
 wire \u_bank_a.grp_q[0][0] ;
 wire \u_bank_a.grp_q[0][1] ;
 wire \u_bank_a.grp_q[0][2] ;
 wire \u_bank_a.grp_q[0][3] ;
 wire \u_bank_a.grp_q[0][4] ;
 wire \u_bank_a.grp_q[0][5] ;
 wire \u_bank_a.grp_q[0][6] ;
 wire \u_bank_a.grp_q[0][7] ;
 wire \u_bank_a.grp_q[0][8] ;
 wire \u_bank_a.grp_q[1][0] ;
 wire \u_bank_a.grp_q[1][1] ;
 wire \u_bank_a.grp_q[1][2] ;
 wire \u_bank_a.grp_q[1][3] ;
 wire \u_bank_a.grp_q[1][4] ;
 wire \u_bank_a.grp_q[1][5] ;
 wire \u_bank_a.grp_q[1][6] ;
 wire \u_bank_a.grp_q[1][7] ;
 wire \u_bank_a.grp_q[1][8] ;
 wire \u_bank_a.grp_q[2][0] ;
 wire \u_bank_a.grp_q[2][1] ;
 wire \u_bank_a.grp_q[2][2] ;
 wire \u_bank_a.grp_q[2][3] ;
 wire \u_bank_a.grp_q[2][4] ;
 wire \u_bank_a.grp_q[2][5] ;
 wire \u_bank_a.grp_q[2][6] ;
 wire \u_bank_a.grp_q[2][7] ;
 wire \u_bank_a.grp_q[2][8] ;
 wire \u_bank_a.grp_q[3][0] ;
 wire \u_bank_a.grp_q[3][1] ;
 wire \u_bank_a.grp_q[3][2] ;
 wire \u_bank_a.grp_q[3][3] ;
 wire \u_bank_a.grp_q[3][4] ;
 wire \u_bank_a.grp_q[3][5] ;
 wire \u_bank_a.grp_q[3][6] ;
 wire \u_bank_a.grp_q[3][7] ;
 wire \u_bank_a.grp_q[3][8] ;
 wire \u_bank_a.mem_q[0][0] ;
 wire \u_bank_a.mem_q[0][1] ;
 wire \u_bank_a.mem_q[0][2] ;
 wire \u_bank_a.mem_q[0][3] ;
 wire \u_bank_a.mem_q[0][4] ;
 wire \u_bank_a.mem_q[0][5] ;
 wire \u_bank_a.mem_q[0][6] ;
 wire \u_bank_a.mem_q[0][7] ;
 wire \u_bank_a.mem_q[0][8] ;
 wire \u_bank_a.mem_q[10][0] ;
 wire \u_bank_a.mem_q[10][1] ;
 wire \u_bank_a.mem_q[10][2] ;
 wire \u_bank_a.mem_q[10][3] ;
 wire \u_bank_a.mem_q[10][4] ;
 wire \u_bank_a.mem_q[10][5] ;
 wire \u_bank_a.mem_q[10][6] ;
 wire \u_bank_a.mem_q[10][7] ;
 wire \u_bank_a.mem_q[10][8] ;
 wire \u_bank_a.mem_q[11][0] ;
 wire \u_bank_a.mem_q[11][1] ;
 wire \u_bank_a.mem_q[11][2] ;
 wire \u_bank_a.mem_q[11][3] ;
 wire \u_bank_a.mem_q[11][4] ;
 wire \u_bank_a.mem_q[11][5] ;
 wire \u_bank_a.mem_q[11][6] ;
 wire \u_bank_a.mem_q[11][7] ;
 wire \u_bank_a.mem_q[11][8] ;
 wire \u_bank_a.mem_q[12][0] ;
 wire \u_bank_a.mem_q[12][1] ;
 wire \u_bank_a.mem_q[12][2] ;
 wire \u_bank_a.mem_q[12][3] ;
 wire \u_bank_a.mem_q[12][4] ;
 wire \u_bank_a.mem_q[12][5] ;
 wire \u_bank_a.mem_q[12][6] ;
 wire \u_bank_a.mem_q[12][7] ;
 wire \u_bank_a.mem_q[12][8] ;
 wire \u_bank_a.mem_q[13][0] ;
 wire \u_bank_a.mem_q[13][1] ;
 wire \u_bank_a.mem_q[13][2] ;
 wire \u_bank_a.mem_q[13][3] ;
 wire \u_bank_a.mem_q[13][4] ;
 wire \u_bank_a.mem_q[13][5] ;
 wire \u_bank_a.mem_q[13][6] ;
 wire \u_bank_a.mem_q[13][7] ;
 wire \u_bank_a.mem_q[13][8] ;
 wire \u_bank_a.mem_q[14][0] ;
 wire \u_bank_a.mem_q[14][1] ;
 wire \u_bank_a.mem_q[14][2] ;
 wire \u_bank_a.mem_q[14][3] ;
 wire \u_bank_a.mem_q[14][4] ;
 wire \u_bank_a.mem_q[14][5] ;
 wire \u_bank_a.mem_q[14][6] ;
 wire \u_bank_a.mem_q[14][7] ;
 wire \u_bank_a.mem_q[14][8] ;
 wire \u_bank_a.mem_q[15][0] ;
 wire \u_bank_a.mem_q[15][1] ;
 wire \u_bank_a.mem_q[15][2] ;
 wire \u_bank_a.mem_q[15][3] ;
 wire \u_bank_a.mem_q[15][4] ;
 wire \u_bank_a.mem_q[15][5] ;
 wire \u_bank_a.mem_q[15][6] ;
 wire \u_bank_a.mem_q[15][7] ;
 wire \u_bank_a.mem_q[15][8] ;
 wire \u_bank_a.mem_q[1][0] ;
 wire \u_bank_a.mem_q[1][1] ;
 wire \u_bank_a.mem_q[1][2] ;
 wire \u_bank_a.mem_q[1][3] ;
 wire \u_bank_a.mem_q[1][4] ;
 wire \u_bank_a.mem_q[1][5] ;
 wire \u_bank_a.mem_q[1][6] ;
 wire \u_bank_a.mem_q[1][7] ;
 wire \u_bank_a.mem_q[1][8] ;
 wire \u_bank_a.mem_q[2][0] ;
 wire \u_bank_a.mem_q[2][1] ;
 wire \u_bank_a.mem_q[2][2] ;
 wire \u_bank_a.mem_q[2][3] ;
 wire \u_bank_a.mem_q[2][4] ;
 wire \u_bank_a.mem_q[2][5] ;
 wire \u_bank_a.mem_q[2][6] ;
 wire \u_bank_a.mem_q[2][7] ;
 wire \u_bank_a.mem_q[2][8] ;
 wire \u_bank_a.mem_q[3][0] ;
 wire \u_bank_a.mem_q[3][1] ;
 wire \u_bank_a.mem_q[3][2] ;
 wire \u_bank_a.mem_q[3][3] ;
 wire \u_bank_a.mem_q[3][4] ;
 wire \u_bank_a.mem_q[3][5] ;
 wire \u_bank_a.mem_q[3][6] ;
 wire \u_bank_a.mem_q[3][7] ;
 wire \u_bank_a.mem_q[3][8] ;
 wire \u_bank_a.mem_q[4][0] ;
 wire \u_bank_a.mem_q[4][1] ;
 wire \u_bank_a.mem_q[4][2] ;
 wire \u_bank_a.mem_q[4][3] ;
 wire \u_bank_a.mem_q[4][4] ;
 wire \u_bank_a.mem_q[4][5] ;
 wire \u_bank_a.mem_q[4][6] ;
 wire \u_bank_a.mem_q[4][7] ;
 wire \u_bank_a.mem_q[4][8] ;
 wire \u_bank_a.mem_q[5][0] ;
 wire \u_bank_a.mem_q[5][1] ;
 wire \u_bank_a.mem_q[5][2] ;
 wire \u_bank_a.mem_q[5][3] ;
 wire \u_bank_a.mem_q[5][4] ;
 wire \u_bank_a.mem_q[5][5] ;
 wire \u_bank_a.mem_q[5][6] ;
 wire \u_bank_a.mem_q[5][7] ;
 wire \u_bank_a.mem_q[5][8] ;
 wire \u_bank_a.mem_q[6][0] ;
 wire \u_bank_a.mem_q[6][1] ;
 wire \u_bank_a.mem_q[6][2] ;
 wire \u_bank_a.mem_q[6][3] ;
 wire \u_bank_a.mem_q[6][4] ;
 wire \u_bank_a.mem_q[6][5] ;
 wire \u_bank_a.mem_q[6][6] ;
 wire \u_bank_a.mem_q[6][7] ;
 wire \u_bank_a.mem_q[6][8] ;
 wire \u_bank_a.mem_q[7][0] ;
 wire \u_bank_a.mem_q[7][1] ;
 wire \u_bank_a.mem_q[7][2] ;
 wire \u_bank_a.mem_q[7][3] ;
 wire \u_bank_a.mem_q[7][4] ;
 wire \u_bank_a.mem_q[7][5] ;
 wire \u_bank_a.mem_q[7][6] ;
 wire \u_bank_a.mem_q[7][7] ;
 wire \u_bank_a.mem_q[7][8] ;
 wire \u_bank_a.mem_q[8][0] ;
 wire \u_bank_a.mem_q[8][1] ;
 wire \u_bank_a.mem_q[8][2] ;
 wire \u_bank_a.mem_q[8][3] ;
 wire \u_bank_a.mem_q[8][4] ;
 wire \u_bank_a.mem_q[8][5] ;
 wire \u_bank_a.mem_q[8][6] ;
 wire \u_bank_a.mem_q[8][7] ;
 wire \u_bank_a.mem_q[8][8] ;
 wire \u_bank_a.mem_q[9][0] ;
 wire \u_bank_a.mem_q[9][1] ;
 wire \u_bank_a.mem_q[9][2] ;
 wire \u_bank_a.mem_q[9][3] ;
 wire \u_bank_a.mem_q[9][4] ;
 wire \u_bank_a.mem_q[9][5] ;
 wire \u_bank_a.mem_q[9][6] ;
 wire \u_bank_a.mem_q[9][7] ;
 wire \u_bank_a.mem_q[9][8] ;
 wire \u_bank_a.stage_tie_hi ;
 wire \u_bank_a.waddr_n[0] ;
 wire \u_bank_a.waddr_n[1] ;
 wire \u_bank_a.waddr_n[2] ;
 wire \u_bank_a.waddr_n[3] ;
 wire \u_bank_a.wdata_dly[0] ;
 wire \u_bank_a.wdata_dly[1] ;
 wire \u_bank_a.wdata_dly[2] ;
 wire \u_bank_a.wdata_dly[3] ;
 wire \u_bank_a.wdata_dly[4] ;
 wire \u_bank_a.wdata_dly[5] ;
 wire \u_bank_a.wdata_dly[6] ;
 wire \u_bank_a.wdata_dly[7] ;
 wire \u_bank_a.wdata_dly[8] ;
 wire \u_bank_a.wdata_lat[0] ;
 wire \u_bank_a.wdata_lat[1] ;
 wire \u_bank_a.wdata_lat[2] ;
 wire \u_bank_a.wdata_lat[3] ;
 wire \u_bank_a.wdata_lat[4] ;
 wire \u_bank_a.wdata_lat[5] ;
 wire \u_bank_a.wdata_lat[6] ;
 wire \u_bank_a.wdata_lat[7] ;
 wire \u_bank_a.wdata_lat[8] ;
 wire \u_bank_a.word_clk[0] ;
 wire \u_bank_a.word_clk[10] ;
 wire \u_bank_a.word_clk[11] ;
 wire \u_bank_a.word_clk[12] ;
 wire \u_bank_a.word_clk[13] ;
 wire \u_bank_a.word_clk[14] ;
 wire \u_bank_a.word_clk[15] ;
 wire \u_bank_a.word_clk[1] ;
 wire \u_bank_a.word_clk[2] ;
 wire \u_bank_a.word_clk[3] ;
 wire \u_bank_a.word_clk[4] ;
 wire \u_bank_a.word_clk[5] ;
 wire \u_bank_a.word_clk[6] ;
 wire \u_bank_a.word_clk[7] ;
 wire \u_bank_a.word_clk[8] ;
 wire \u_bank_a.word_clk[9] ;
 wire \u_bank_a.word_en[0] ;
 wire \u_bank_a.word_en[10] ;
 wire \u_bank_a.word_en[11] ;
 wire \u_bank_a.word_en[12] ;
 wire \u_bank_a.word_en[13] ;
 wire \u_bank_a.word_en[14] ;
 wire \u_bank_a.word_en[15] ;
 wire \u_bank_a.word_en[1] ;
 wire \u_bank_a.word_en[2] ;
 wire \u_bank_a.word_en[3] ;
 wire \u_bank_a.word_en[4] ;
 wire \u_bank_a.word_en[5] ;
 wire \u_bank_a.word_en[6] ;
 wire \u_bank_a.word_en[7] ;
 wire \u_bank_a.word_en[8] ;
 wire \u_bank_a.word_en[9] ;
 wire \u_bank_b.blk_en[0] ;
 wire \u_bank_b.blk_en[1] ;
 wire \u_bank_b.blk_en[2] ;
 wire \u_bank_b.blk_en[3] ;
 wire \u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ;
 wire \u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ;
 wire \u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ;
 wire \u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ;
 wire \u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ;
 wire \u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ;
 wire \u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ;
 wire \u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ;
 wire \u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ;
 wire \u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ;
 wire \u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ;
 wire \u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ;
 wire \u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ;
 wire \u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ;
 wire \u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ;
 wire \u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ;
 wire \u_bank_b.grp_q[0][0] ;
 wire \u_bank_b.grp_q[0][1] ;
 wire \u_bank_b.grp_q[0][2] ;
 wire \u_bank_b.grp_q[0][3] ;
 wire \u_bank_b.grp_q[0][4] ;
 wire \u_bank_b.grp_q[0][5] ;
 wire \u_bank_b.grp_q[0][6] ;
 wire \u_bank_b.grp_q[0][7] ;
 wire \u_bank_b.grp_q[0][8] ;
 wire \u_bank_b.grp_q[1][0] ;
 wire \u_bank_b.grp_q[1][1] ;
 wire \u_bank_b.grp_q[1][2] ;
 wire \u_bank_b.grp_q[1][3] ;
 wire \u_bank_b.grp_q[1][4] ;
 wire \u_bank_b.grp_q[1][5] ;
 wire \u_bank_b.grp_q[1][6] ;
 wire \u_bank_b.grp_q[1][7] ;
 wire \u_bank_b.grp_q[1][8] ;
 wire \u_bank_b.grp_q[2][0] ;
 wire \u_bank_b.grp_q[2][1] ;
 wire \u_bank_b.grp_q[2][2] ;
 wire \u_bank_b.grp_q[2][3] ;
 wire \u_bank_b.grp_q[2][4] ;
 wire \u_bank_b.grp_q[2][5] ;
 wire \u_bank_b.grp_q[2][6] ;
 wire \u_bank_b.grp_q[2][7] ;
 wire \u_bank_b.grp_q[2][8] ;
 wire \u_bank_b.grp_q[3][0] ;
 wire \u_bank_b.grp_q[3][1] ;
 wire \u_bank_b.grp_q[3][2] ;
 wire \u_bank_b.grp_q[3][3] ;
 wire \u_bank_b.grp_q[3][4] ;
 wire \u_bank_b.grp_q[3][5] ;
 wire \u_bank_b.grp_q[3][6] ;
 wire \u_bank_b.grp_q[3][7] ;
 wire \u_bank_b.grp_q[3][8] ;
 wire \u_bank_b.mem_q[0][0] ;
 wire \u_bank_b.mem_q[0][1] ;
 wire \u_bank_b.mem_q[0][2] ;
 wire \u_bank_b.mem_q[0][3] ;
 wire \u_bank_b.mem_q[0][4] ;
 wire \u_bank_b.mem_q[0][5] ;
 wire \u_bank_b.mem_q[0][6] ;
 wire \u_bank_b.mem_q[0][7] ;
 wire \u_bank_b.mem_q[0][8] ;
 wire \u_bank_b.mem_q[10][0] ;
 wire \u_bank_b.mem_q[10][1] ;
 wire \u_bank_b.mem_q[10][2] ;
 wire \u_bank_b.mem_q[10][3] ;
 wire \u_bank_b.mem_q[10][4] ;
 wire \u_bank_b.mem_q[10][5] ;
 wire \u_bank_b.mem_q[10][6] ;
 wire \u_bank_b.mem_q[10][7] ;
 wire \u_bank_b.mem_q[10][8] ;
 wire \u_bank_b.mem_q[11][0] ;
 wire \u_bank_b.mem_q[11][1] ;
 wire \u_bank_b.mem_q[11][2] ;
 wire \u_bank_b.mem_q[11][3] ;
 wire \u_bank_b.mem_q[11][4] ;
 wire \u_bank_b.mem_q[11][5] ;
 wire \u_bank_b.mem_q[11][6] ;
 wire \u_bank_b.mem_q[11][7] ;
 wire \u_bank_b.mem_q[11][8] ;
 wire \u_bank_b.mem_q[12][0] ;
 wire \u_bank_b.mem_q[12][1] ;
 wire \u_bank_b.mem_q[12][2] ;
 wire \u_bank_b.mem_q[12][3] ;
 wire \u_bank_b.mem_q[12][4] ;
 wire \u_bank_b.mem_q[12][5] ;
 wire \u_bank_b.mem_q[12][6] ;
 wire \u_bank_b.mem_q[12][7] ;
 wire \u_bank_b.mem_q[12][8] ;
 wire \u_bank_b.mem_q[13][0] ;
 wire \u_bank_b.mem_q[13][1] ;
 wire \u_bank_b.mem_q[13][2] ;
 wire \u_bank_b.mem_q[13][3] ;
 wire \u_bank_b.mem_q[13][4] ;
 wire \u_bank_b.mem_q[13][5] ;
 wire \u_bank_b.mem_q[13][6] ;
 wire \u_bank_b.mem_q[13][7] ;
 wire \u_bank_b.mem_q[13][8] ;
 wire \u_bank_b.mem_q[14][0] ;
 wire \u_bank_b.mem_q[14][1] ;
 wire \u_bank_b.mem_q[14][2] ;
 wire \u_bank_b.mem_q[14][3] ;
 wire \u_bank_b.mem_q[14][4] ;
 wire \u_bank_b.mem_q[14][5] ;
 wire \u_bank_b.mem_q[14][6] ;
 wire \u_bank_b.mem_q[14][7] ;
 wire \u_bank_b.mem_q[14][8] ;
 wire \u_bank_b.mem_q[15][0] ;
 wire \u_bank_b.mem_q[15][1] ;
 wire \u_bank_b.mem_q[15][2] ;
 wire \u_bank_b.mem_q[15][3] ;
 wire \u_bank_b.mem_q[15][4] ;
 wire \u_bank_b.mem_q[15][5] ;
 wire \u_bank_b.mem_q[15][6] ;
 wire \u_bank_b.mem_q[15][7] ;
 wire \u_bank_b.mem_q[15][8] ;
 wire \u_bank_b.mem_q[1][0] ;
 wire \u_bank_b.mem_q[1][1] ;
 wire \u_bank_b.mem_q[1][2] ;
 wire \u_bank_b.mem_q[1][3] ;
 wire \u_bank_b.mem_q[1][4] ;
 wire \u_bank_b.mem_q[1][5] ;
 wire \u_bank_b.mem_q[1][6] ;
 wire \u_bank_b.mem_q[1][7] ;
 wire \u_bank_b.mem_q[1][8] ;
 wire \u_bank_b.mem_q[2][0] ;
 wire \u_bank_b.mem_q[2][1] ;
 wire \u_bank_b.mem_q[2][2] ;
 wire \u_bank_b.mem_q[2][3] ;
 wire \u_bank_b.mem_q[2][4] ;
 wire \u_bank_b.mem_q[2][5] ;
 wire \u_bank_b.mem_q[2][6] ;
 wire \u_bank_b.mem_q[2][7] ;
 wire \u_bank_b.mem_q[2][8] ;
 wire \u_bank_b.mem_q[3][0] ;
 wire \u_bank_b.mem_q[3][1] ;
 wire \u_bank_b.mem_q[3][2] ;
 wire \u_bank_b.mem_q[3][3] ;
 wire \u_bank_b.mem_q[3][4] ;
 wire \u_bank_b.mem_q[3][5] ;
 wire \u_bank_b.mem_q[3][6] ;
 wire \u_bank_b.mem_q[3][7] ;
 wire \u_bank_b.mem_q[3][8] ;
 wire \u_bank_b.mem_q[4][0] ;
 wire \u_bank_b.mem_q[4][1] ;
 wire \u_bank_b.mem_q[4][2] ;
 wire \u_bank_b.mem_q[4][3] ;
 wire \u_bank_b.mem_q[4][4] ;
 wire \u_bank_b.mem_q[4][5] ;
 wire \u_bank_b.mem_q[4][6] ;
 wire \u_bank_b.mem_q[4][7] ;
 wire \u_bank_b.mem_q[4][8] ;
 wire \u_bank_b.mem_q[5][0] ;
 wire \u_bank_b.mem_q[5][1] ;
 wire \u_bank_b.mem_q[5][2] ;
 wire \u_bank_b.mem_q[5][3] ;
 wire \u_bank_b.mem_q[5][4] ;
 wire \u_bank_b.mem_q[5][5] ;
 wire \u_bank_b.mem_q[5][6] ;
 wire \u_bank_b.mem_q[5][7] ;
 wire \u_bank_b.mem_q[5][8] ;
 wire \u_bank_b.mem_q[6][0] ;
 wire \u_bank_b.mem_q[6][1] ;
 wire \u_bank_b.mem_q[6][2] ;
 wire \u_bank_b.mem_q[6][3] ;
 wire \u_bank_b.mem_q[6][4] ;
 wire \u_bank_b.mem_q[6][5] ;
 wire \u_bank_b.mem_q[6][6] ;
 wire \u_bank_b.mem_q[6][7] ;
 wire \u_bank_b.mem_q[6][8] ;
 wire \u_bank_b.mem_q[7][0] ;
 wire \u_bank_b.mem_q[7][1] ;
 wire \u_bank_b.mem_q[7][2] ;
 wire \u_bank_b.mem_q[7][3] ;
 wire \u_bank_b.mem_q[7][4] ;
 wire \u_bank_b.mem_q[7][5] ;
 wire \u_bank_b.mem_q[7][6] ;
 wire \u_bank_b.mem_q[7][7] ;
 wire \u_bank_b.mem_q[7][8] ;
 wire \u_bank_b.mem_q[8][0] ;
 wire \u_bank_b.mem_q[8][1] ;
 wire \u_bank_b.mem_q[8][2] ;
 wire \u_bank_b.mem_q[8][3] ;
 wire \u_bank_b.mem_q[8][4] ;
 wire \u_bank_b.mem_q[8][5] ;
 wire \u_bank_b.mem_q[8][6] ;
 wire \u_bank_b.mem_q[8][7] ;
 wire \u_bank_b.mem_q[8][8] ;
 wire \u_bank_b.mem_q[9][0] ;
 wire \u_bank_b.mem_q[9][1] ;
 wire \u_bank_b.mem_q[9][2] ;
 wire \u_bank_b.mem_q[9][3] ;
 wire \u_bank_b.mem_q[9][4] ;
 wire \u_bank_b.mem_q[9][5] ;
 wire \u_bank_b.mem_q[9][6] ;
 wire \u_bank_b.mem_q[9][7] ;
 wire \u_bank_b.mem_q[9][8] ;
 wire \u_bank_b.stage_tie_hi ;
 wire \u_bank_b.waddr_n[0] ;
 wire \u_bank_b.waddr_n[1] ;
 wire \u_bank_b.waddr_n[2] ;
 wire \u_bank_b.waddr_n[3] ;
 wire \u_bank_b.wdata_dly[0] ;
 wire \u_bank_b.wdata_dly[1] ;
 wire \u_bank_b.wdata_dly[2] ;
 wire \u_bank_b.wdata_dly[3] ;
 wire \u_bank_b.wdata_dly[4] ;
 wire \u_bank_b.wdata_dly[5] ;
 wire \u_bank_b.wdata_dly[6] ;
 wire \u_bank_b.wdata_dly[7] ;
 wire \u_bank_b.wdata_dly[8] ;
 wire \u_bank_b.wdata_lat[0] ;
 wire \u_bank_b.wdata_lat[1] ;
 wire \u_bank_b.wdata_lat[2] ;
 wire \u_bank_b.wdata_lat[3] ;
 wire \u_bank_b.wdata_lat[4] ;
 wire \u_bank_b.wdata_lat[5] ;
 wire \u_bank_b.wdata_lat[6] ;
 wire \u_bank_b.wdata_lat[7] ;
 wire \u_bank_b.wdata_lat[8] ;
 wire \u_bank_b.word_clk[0] ;
 wire \u_bank_b.word_clk[10] ;
 wire \u_bank_b.word_clk[11] ;
 wire \u_bank_b.word_clk[12] ;
 wire \u_bank_b.word_clk[13] ;
 wire \u_bank_b.word_clk[14] ;
 wire \u_bank_b.word_clk[15] ;
 wire \u_bank_b.word_clk[1] ;
 wire \u_bank_b.word_clk[2] ;
 wire \u_bank_b.word_clk[3] ;
 wire \u_bank_b.word_clk[4] ;
 wire \u_bank_b.word_clk[5] ;
 wire \u_bank_b.word_clk[6] ;
 wire \u_bank_b.word_clk[7] ;
 wire \u_bank_b.word_clk[8] ;
 wire \u_bank_b.word_clk[9] ;
 wire \u_bank_b.word_en[0] ;
 wire \u_bank_b.word_en[10] ;
 wire \u_bank_b.word_en[11] ;
 wire \u_bank_b.word_en[12] ;
 wire \u_bank_b.word_en[13] ;
 wire \u_bank_b.word_en[14] ;
 wire \u_bank_b.word_en[15] ;
 wire \u_bank_b.word_en[1] ;
 wire \u_bank_b.word_en[2] ;
 wire \u_bank_b.word_en[3] ;
 wire \u_bank_b.word_en[4] ;
 wire \u_bank_b.word_en[5] ;
 wire \u_bank_b.word_en[6] ;
 wire \u_bank_b.word_en[7] ;
 wire \u_bank_b.word_en[8] ;
 wire \u_bank_b.word_en[9] ;

 sg13cmos5l_decap_4 FILLER_0_145 ();
 sg13cmos5l_fill_2 FILLER_0_149 ();
 sg13cmos5l_decap_4 FILLER_0_167 ();
 sg13cmos5l_fill_2 FILLER_0_171 ();
 sg13cmos5l_decap_4 FILLER_10_145 ();
 sg13cmos5l_fill_2 FILLER_10_149 ();
 sg13cmos5l_decap_8 FILLER_10_160 ();
 sg13cmos5l_decap_4 FILLER_10_167 ();
 sg13cmos5l_fill_2 FILLER_10_171 ();
 sg13cmos5l_decap_4 FILLER_11_145 ();
 sg13cmos5l_fill_2 FILLER_11_149 ();
 sg13cmos5l_decap_8 FILLER_11_160 ();
 sg13cmos5l_decap_4 FILLER_11_167 ();
 sg13cmos5l_fill_2 FILLER_11_171 ();
 sg13cmos5l_decap_4 FILLER_12_145 ();
 sg13cmos5l_fill_2 FILLER_12_149 ();
 sg13cmos5l_decap_8 FILLER_12_160 ();
 sg13cmos5l_decap_4 FILLER_12_167 ();
 sg13cmos5l_fill_2 FILLER_12_171 ();
 sg13cmos5l_decap_4 FILLER_13_145 ();
 sg13cmos5l_fill_2 FILLER_13_149 ();
 sg13cmos5l_decap_8 FILLER_13_160 ();
 sg13cmos5l_decap_4 FILLER_13_167 ();
 sg13cmos5l_fill_2 FILLER_13_171 ();
 sg13cmos5l_decap_4 FILLER_14_145 ();
 sg13cmos5l_fill_2 FILLER_14_149 ();
 sg13cmos5l_decap_8 FILLER_14_160 ();
 sg13cmos5l_decap_4 FILLER_14_167 ();
 sg13cmos5l_fill_2 FILLER_14_171 ();
 sg13cmos5l_decap_8 FILLER_15_144 ();
 sg13cmos5l_decap_8 FILLER_15_160 ();
 sg13cmos5l_decap_4 FILLER_15_167 ();
 sg13cmos5l_fill_2 FILLER_15_171 ();
 sg13cmos5l_decap_4 FILLER_16_145 ();
 sg13cmos5l_fill_2 FILLER_16_149 ();
 sg13cmos5l_decap_4 FILLER_16_167 ();
 sg13cmos5l_fill_2 FILLER_16_171 ();
 sg13cmos5l_decap_4 FILLER_17_145 ();
 sg13cmos5l_fill_2 FILLER_17_149 ();
 sg13cmos5l_decap_4 FILLER_17_167 ();
 sg13cmos5l_fill_2 FILLER_17_171 ();
 sg13cmos5l_decap_4 FILLER_18_145 ();
 sg13cmos5l_fill_2 FILLER_18_149 ();
 sg13cmos5l_decap_4 FILLER_18_167 ();
 sg13cmos5l_fill_2 FILLER_18_171 ();
 sg13cmos5l_decap_4 FILLER_19_145 ();
 sg13cmos5l_fill_2 FILLER_19_149 ();
 sg13cmos5l_decap_4 FILLER_19_167 ();
 sg13cmos5l_fill_2 FILLER_19_171 ();
 sg13cmos5l_decap_4 FILLER_1_145 ();
 sg13cmos5l_fill_2 FILLER_1_149 ();
 sg13cmos5l_decap_4 FILLER_1_167 ();
 sg13cmos5l_fill_2 FILLER_1_171 ();
 sg13cmos5l_decap_4 FILLER_20_145 ();
 sg13cmos5l_fill_2 FILLER_20_149 ();
 sg13cmos5l_decap_4 FILLER_20_167 ();
 sg13cmos5l_fill_2 FILLER_20_171 ();
 sg13cmos5l_decap_4 FILLER_21_145 ();
 sg13cmos5l_fill_2 FILLER_21_149 ();
 sg13cmos5l_decap_4 FILLER_21_167 ();
 sg13cmos5l_fill_2 FILLER_21_171 ();
 sg13cmos5l_decap_4 FILLER_22_145 ();
 sg13cmos5l_fill_2 FILLER_22_149 ();
 sg13cmos5l_decap_4 FILLER_22_167 ();
 sg13cmos5l_fill_2 FILLER_22_171 ();
 sg13cmos5l_decap_4 FILLER_23_145 ();
 sg13cmos5l_fill_2 FILLER_23_149 ();
 sg13cmos5l_decap_4 FILLER_23_167 ();
 sg13cmos5l_fill_2 FILLER_23_171 ();
 sg13cmos5l_decap_4 FILLER_24_145 ();
 sg13cmos5l_fill_2 FILLER_24_149 ();
 sg13cmos5l_decap_4 FILLER_24_167 ();
 sg13cmos5l_fill_2 FILLER_24_171 ();
 sg13cmos5l_decap_4 FILLER_25_145 ();
 sg13cmos5l_fill_2 FILLER_25_149 ();
 sg13cmos5l_decap_8 FILLER_25_160 ();
 sg13cmos5l_decap_4 FILLER_25_167 ();
 sg13cmos5l_fill_2 FILLER_25_171 ();
 sg13cmos5l_decap_4 FILLER_26_145 ();
 sg13cmos5l_fill_2 FILLER_26_149 ();
 sg13cmos5l_decap_8 FILLER_26_160 ();
 sg13cmos5l_decap_4 FILLER_26_167 ();
 sg13cmos5l_fill_2 FILLER_26_171 ();
 sg13cmos5l_decap_4 FILLER_27_145 ();
 sg13cmos5l_fill_2 FILLER_27_149 ();
 sg13cmos5l_decap_8 FILLER_27_160 ();
 sg13cmos5l_decap_4 FILLER_27_167 ();
 sg13cmos5l_fill_2 FILLER_27_171 ();
 sg13cmos5l_decap_4 FILLER_28_145 ();
 sg13cmos5l_fill_2 FILLER_28_149 ();
 sg13cmos5l_decap_8 FILLER_28_160 ();
 sg13cmos5l_decap_4 FILLER_28_167 ();
 sg13cmos5l_fill_2 FILLER_28_171 ();
 sg13cmos5l_decap_4 FILLER_29_145 ();
 sg13cmos5l_fill_2 FILLER_29_149 ();
 sg13cmos5l_decap_8 FILLER_29_160 ();
 sg13cmos5l_decap_4 FILLER_29_167 ();
 sg13cmos5l_fill_2 FILLER_29_171 ();
 sg13cmos5l_decap_4 FILLER_2_145 ();
 sg13cmos5l_fill_2 FILLER_2_149 ();
 sg13cmos5l_decap_4 FILLER_2_167 ();
 sg13cmos5l_fill_2 FILLER_2_171 ();
 sg13cmos5l_decap_4 FILLER_30_145 ();
 sg13cmos5l_fill_2 FILLER_30_149 ();
 sg13cmos5l_decap_8 FILLER_30_160 ();
 sg13cmos5l_decap_4 FILLER_30_167 ();
 sg13cmos5l_fill_2 FILLER_30_171 ();
 sg13cmos5l_decap_8 FILLER_31_144 ();
 sg13cmos5l_decap_8 FILLER_31_160 ();
 sg13cmos5l_decap_4 FILLER_31_167 ();
 sg13cmos5l_fill_2 FILLER_31_171 ();
 sg13cmos5l_decap_4 FILLER_3_145 ();
 sg13cmos5l_fill_2 FILLER_3_149 ();
 sg13cmos5l_decap_4 FILLER_3_167 ();
 sg13cmos5l_fill_2 FILLER_3_171 ();
 sg13cmos5l_decap_4 FILLER_4_145 ();
 sg13cmos5l_fill_2 FILLER_4_149 ();
 sg13cmos5l_decap_4 FILLER_4_167 ();
 sg13cmos5l_fill_2 FILLER_4_171 ();
 sg13cmos5l_decap_4 FILLER_5_145 ();
 sg13cmos5l_fill_2 FILLER_5_149 ();
 sg13cmos5l_decap_4 FILLER_5_167 ();
 sg13cmos5l_fill_2 FILLER_5_171 ();
 sg13cmos5l_decap_4 FILLER_6_145 ();
 sg13cmos5l_fill_2 FILLER_6_149 ();
 sg13cmos5l_decap_4 FILLER_6_167 ();
 sg13cmos5l_fill_2 FILLER_6_171 ();
 sg13cmos5l_decap_4 FILLER_7_145 ();
 sg13cmos5l_fill_2 FILLER_7_149 ();
 sg13cmos5l_decap_4 FILLER_7_167 ();
 sg13cmos5l_fill_2 FILLER_7_171 ();
 sg13cmos5l_decap_4 FILLER_8_145 ();
 sg13cmos5l_fill_2 FILLER_8_149 ();
 sg13cmos5l_decap_4 FILLER_8_167 ();
 sg13cmos5l_fill_2 FILLER_8_171 ();
 sg13cmos5l_decap_4 FILLER_9_145 ();
 sg13cmos5l_fill_2 FILLER_9_149 ();
 sg13cmos5l_decap_8 FILLER_9_160 ();
 sg13cmos5l_decap_4 FILLER_9_167 ();
 sg13cmos5l_fill_2 FILLER_9_171 ();
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[0].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][0] ),
    .A1(\u_bank_a.grp_q[1][0] ),
    .A2(\u_bank_a.grp_q[2][0] ),
    .A3(\u_bank_a.grp_q[3][0] ),
    .S1(a_raddr[3]),
    .X(a_rdata[0]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[0].u_hold  (.A(\u_bank_a.wdata_lat[0] ),
    .X(\u_bank_a.wdata_dly[0] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[0].u_stage  (.D(a_wdata[0]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[0] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[1].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][1] ),
    .A1(\u_bank_a.grp_q[1][1] ),
    .A2(\u_bank_a.grp_q[2][1] ),
    .A3(\u_bank_a.grp_q[3][1] ),
    .S1(a_raddr[3]),
    .X(a_rdata[1]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[1].u_hold  (.A(\u_bank_a.wdata_lat[1] ),
    .X(\u_bank_a.wdata_dly[1] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[1].u_stage  (.D(a_wdata[1]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[1] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[2].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][2] ),
    .A1(\u_bank_a.grp_q[1][2] ),
    .A2(\u_bank_a.grp_q[2][2] ),
    .A3(\u_bank_a.grp_q[3][2] ),
    .S1(a_raddr[3]),
    .X(a_rdata[2]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[2].u_hold  (.A(\u_bank_a.wdata_lat[2] ),
    .X(\u_bank_a.wdata_dly[2] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[2].u_stage  (.D(a_wdata[2]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[2] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[3].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][3] ),
    .A1(\u_bank_a.grp_q[1][3] ),
    .A2(\u_bank_a.grp_q[2][3] ),
    .A3(\u_bank_a.grp_q[3][3] ),
    .S1(a_raddr[3]),
    .X(a_rdata[3]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[3].u_hold  (.A(\u_bank_a.wdata_lat[3] ),
    .X(\u_bank_a.wdata_dly[3] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[3].u_stage  (.D(a_wdata[3]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[3] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[4].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][4] ),
    .A1(\u_bank_a.grp_q[1][4] ),
    .A2(\u_bank_a.grp_q[2][4] ),
    .A3(\u_bank_a.grp_q[3][4] ),
    .S1(a_raddr[3]),
    .X(a_rdata[4]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[4].u_hold  (.A(\u_bank_a.wdata_lat[4] ),
    .X(\u_bank_a.wdata_dly[4] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[4].u_stage  (.D(a_wdata[4]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[4] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[5].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][5] ),
    .A1(\u_bank_a.grp_q[1][5] ),
    .A2(\u_bank_a.grp_q[2][5] ),
    .A3(\u_bank_a.grp_q[3][5] ),
    .S1(a_raddr[3]),
    .X(a_rdata[5]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[5].u_hold  (.A(\u_bank_a.wdata_lat[5] ),
    .X(\u_bank_a.wdata_dly[5] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[5].u_stage  (.D(a_wdata[5]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[5] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[6].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][6] ),
    .A1(\u_bank_a.grp_q[1][6] ),
    .A2(\u_bank_a.grp_q[2][6] ),
    .A3(\u_bank_a.grp_q[3][6] ),
    .S1(a_raddr[3]),
    .X(a_rdata[6]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[6].u_hold  (.A(\u_bank_a.wdata_lat[6] ),
    .X(\u_bank_a.wdata_dly[6] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[6].u_stage  (.D(a_wdata[6]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[6] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[7].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][7] ),
    .A1(\u_bank_a.grp_q[1][7] ),
    .A2(\u_bank_a.grp_q[2][7] ),
    .A3(\u_bank_a.grp_q[3][7] ),
    .S1(a_raddr[3]),
    .X(a_rdata[7]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[7].u_hold  (.A(\u_bank_a.wdata_lat[7] ),
    .X(\u_bank_a.wdata_dly[7] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[7].u_stage  (.D(a_wdata[7]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[7] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_col[8].u_fmux  (.S0(a_raddr[2]),
    .A0(\u_bank_a.grp_q[0][8] ),
    .A1(\u_bank_a.grp_q[1][8] ),
    .A2(\u_bank_a.grp_q[2][8] ),
    .A3(\u_bank_a.grp_q[3][8] ),
    .S1(a_raddr[3]),
    .X(a_rdata[8]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_a.gen_col[8].u_hold  (.A(\u_bank_a.wdata_lat[8] ),
    .X(\u_bank_a.wdata_dly[8] ));
 sg13cmos5l_dllrq_1 \u_bank_a.gen_col[8].u_stage  (.D(a_wdata[8]),
    .GATE_N(clk),
    .RESET_B(\u_bank_a.stage_tie_hi ),
    .Q(\u_bank_a.wdata_lat[8] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[0].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][0] ),
    .A1(\u_bank_a.mem_q[1][0] ),
    .A2(\u_bank_a.mem_q[2][0] ),
    .A3(\u_bank_a.mem_q[3][0] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][0] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[1].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][1] ),
    .A1(\u_bank_a.mem_q[1][1] ),
    .A2(\u_bank_a.mem_q[2][1] ),
    .A3(\u_bank_a.mem_q[3][1] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][1] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[2].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][2] ),
    .A1(\u_bank_a.mem_q[1][2] ),
    .A2(\u_bank_a.mem_q[2][2] ),
    .A3(\u_bank_a.mem_q[3][2] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][2] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[3].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][3] ),
    .A1(\u_bank_a.mem_q[1][3] ),
    .A2(\u_bank_a.mem_q[2][3] ),
    .A3(\u_bank_a.mem_q[3][3] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][3] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[4].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][4] ),
    .A1(\u_bank_a.mem_q[1][4] ),
    .A2(\u_bank_a.mem_q[2][4] ),
    .A3(\u_bank_a.mem_q[3][4] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][4] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[5].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][5] ),
    .A1(\u_bank_a.mem_q[1][5] ),
    .A2(\u_bank_a.mem_q[2][5] ),
    .A3(\u_bank_a.mem_q[3][5] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][5] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[6].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][6] ),
    .A1(\u_bank_a.mem_q[1][6] ),
    .A2(\u_bank_a.mem_q[2][6] ),
    .A3(\u_bank_a.mem_q[3][6] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][6] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[7].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][7] ),
    .A1(\u_bank_a.mem_q[1][7] ),
    .A2(\u_bank_a.mem_q[2][7] ),
    .A3(\u_bank_a.mem_q[3][7] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][7] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[0].gen_gmux[8].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[0][8] ),
    .A1(\u_bank_a.mem_q[1][8] ),
    .A2(\u_bank_a.mem_q[2][8] ),
    .A3(\u_bank_a.mem_q[3][8] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[0][8] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[0].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[0] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[0][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[0].gen_word[0].u_icg  (.GATE(\u_bank_a.word_en[0] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[0] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[0].gen_word[0].u_tiehi  (.L_HI(\u_bank_a.gen_grp[0].gen_word[0].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[1].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[1] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[1][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[0].gen_word[1].u_icg  (.GATE(\u_bank_a.word_en[1] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[1] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[0].gen_word[1].u_tiehi  (.L_HI(\u_bank_a.gen_grp[0].gen_word[1].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[2].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[2] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[2][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[0].gen_word[2].u_icg  (.GATE(\u_bank_a.word_en[2] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[2] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[0].gen_word[2].u_tiehi  (.L_HI(\u_bank_a.gen_grp[0].gen_word[2].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[0].gen_word[3].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[3] ),
    .RESET_B(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[3][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[0].gen_word[3].u_icg  (.GATE(\u_bank_a.word_en[3] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[3] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[0].gen_word[3].u_tiehi  (.L_HI(\u_bank_a.gen_grp[0].gen_word[3].row_tie_hi ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[0].u_dec0  (.X(\u_bank_a.word_en[0] ),
    .A(\u_bank_a.blk_en[0] ),
    .B(\u_bank_a.waddr_n[1] ),
    .C(\u_bank_a.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[0].u_dec1  (.X(\u_bank_a.word_en[1] ),
    .A(\u_bank_a.blk_en[0] ),
    .B(\u_bank_a.waddr_n[1] ),
    .C(a_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[0].u_dec2  (.X(\u_bank_a.word_en[2] ),
    .A(\u_bank_a.blk_en[0] ),
    .B(a_waddr[1]),
    .C(\u_bank_a.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[0].u_dec3  (.X(\u_bank_a.word_en[3] ),
    .A(\u_bank_a.blk_en[0] ),
    .B(a_waddr[1]),
    .C(a_waddr[0]));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[0].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][0] ),
    .A1(\u_bank_a.mem_q[5][0] ),
    .A2(\u_bank_a.mem_q[6][0] ),
    .A3(\u_bank_a.mem_q[7][0] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][0] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[1].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][1] ),
    .A1(\u_bank_a.mem_q[5][1] ),
    .A2(\u_bank_a.mem_q[6][1] ),
    .A3(\u_bank_a.mem_q[7][1] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][1] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[2].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][2] ),
    .A1(\u_bank_a.mem_q[5][2] ),
    .A2(\u_bank_a.mem_q[6][2] ),
    .A3(\u_bank_a.mem_q[7][2] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][2] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[3].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][3] ),
    .A1(\u_bank_a.mem_q[5][3] ),
    .A2(\u_bank_a.mem_q[6][3] ),
    .A3(\u_bank_a.mem_q[7][3] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][3] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[4].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][4] ),
    .A1(\u_bank_a.mem_q[5][4] ),
    .A2(\u_bank_a.mem_q[6][4] ),
    .A3(\u_bank_a.mem_q[7][4] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][4] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[5].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][5] ),
    .A1(\u_bank_a.mem_q[5][5] ),
    .A2(\u_bank_a.mem_q[6][5] ),
    .A3(\u_bank_a.mem_q[7][5] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][5] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[6].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][6] ),
    .A1(\u_bank_a.mem_q[5][6] ),
    .A2(\u_bank_a.mem_q[6][6] ),
    .A3(\u_bank_a.mem_q[7][6] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][6] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[7].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][7] ),
    .A1(\u_bank_a.mem_q[5][7] ),
    .A2(\u_bank_a.mem_q[6][7] ),
    .A3(\u_bank_a.mem_q[7][7] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][7] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[1].gen_gmux[8].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[4][8] ),
    .A1(\u_bank_a.mem_q[5][8] ),
    .A2(\u_bank_a.mem_q[6][8] ),
    .A3(\u_bank_a.mem_q[7][8] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[1][8] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[0].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[4] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[4][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[1].gen_word[0].u_icg  (.GATE(\u_bank_a.word_en[4] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[4] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[1].gen_word[0].u_tiehi  (.L_HI(\u_bank_a.gen_grp[1].gen_word[0].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[1].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[5] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[5][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[1].gen_word[1].u_icg  (.GATE(\u_bank_a.word_en[5] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[5] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[1].gen_word[1].u_tiehi  (.L_HI(\u_bank_a.gen_grp[1].gen_word[1].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[2].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[6] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[6][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[1].gen_word[2].u_icg  (.GATE(\u_bank_a.word_en[6] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[6] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[1].gen_word[2].u_tiehi  (.L_HI(\u_bank_a.gen_grp[1].gen_word[2].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[1].gen_word[3].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[7] ),
    .RESET_B(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[7][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[1].gen_word[3].u_icg  (.GATE(\u_bank_a.word_en[7] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[7] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[1].gen_word[3].u_tiehi  (.L_HI(\u_bank_a.gen_grp[1].gen_word[3].row_tie_hi ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[1].u_dec0  (.X(\u_bank_a.word_en[4] ),
    .A(\u_bank_a.blk_en[1] ),
    .B(\u_bank_a.waddr_n[1] ),
    .C(\u_bank_a.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[1].u_dec1  (.X(\u_bank_a.word_en[5] ),
    .A(\u_bank_a.blk_en[1] ),
    .B(\u_bank_a.waddr_n[1] ),
    .C(a_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[1].u_dec2  (.X(\u_bank_a.word_en[6] ),
    .A(\u_bank_a.blk_en[1] ),
    .B(a_waddr[1]),
    .C(\u_bank_a.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[1].u_dec3  (.X(\u_bank_a.word_en[7] ),
    .A(\u_bank_a.blk_en[1] ),
    .B(a_waddr[1]),
    .C(a_waddr[0]));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[0].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][0] ),
    .A1(\u_bank_a.mem_q[9][0] ),
    .A2(\u_bank_a.mem_q[10][0] ),
    .A3(\u_bank_a.mem_q[11][0] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][0] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[1].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][1] ),
    .A1(\u_bank_a.mem_q[9][1] ),
    .A2(\u_bank_a.mem_q[10][1] ),
    .A3(\u_bank_a.mem_q[11][1] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][1] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[2].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][2] ),
    .A1(\u_bank_a.mem_q[9][2] ),
    .A2(\u_bank_a.mem_q[10][2] ),
    .A3(\u_bank_a.mem_q[11][2] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][2] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[3].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][3] ),
    .A1(\u_bank_a.mem_q[9][3] ),
    .A2(\u_bank_a.mem_q[10][3] ),
    .A3(\u_bank_a.mem_q[11][3] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][3] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[4].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][4] ),
    .A1(\u_bank_a.mem_q[9][4] ),
    .A2(\u_bank_a.mem_q[10][4] ),
    .A3(\u_bank_a.mem_q[11][4] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][4] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[5].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][5] ),
    .A1(\u_bank_a.mem_q[9][5] ),
    .A2(\u_bank_a.mem_q[10][5] ),
    .A3(\u_bank_a.mem_q[11][5] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][5] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[6].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][6] ),
    .A1(\u_bank_a.mem_q[9][6] ),
    .A2(\u_bank_a.mem_q[10][6] ),
    .A3(\u_bank_a.mem_q[11][6] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][6] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[7].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][7] ),
    .A1(\u_bank_a.mem_q[9][7] ),
    .A2(\u_bank_a.mem_q[10][7] ),
    .A3(\u_bank_a.mem_q[11][7] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][7] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[2].gen_gmux[8].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[8][8] ),
    .A1(\u_bank_a.mem_q[9][8] ),
    .A2(\u_bank_a.mem_q[10][8] ),
    .A3(\u_bank_a.mem_q[11][8] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[2][8] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[0].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[8] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[8][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[2].gen_word[0].u_icg  (.GATE(\u_bank_a.word_en[8] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[8] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[2].gen_word[0].u_tiehi  (.L_HI(\u_bank_a.gen_grp[2].gen_word[0].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[1].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[9] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[9][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[2].gen_word[1].u_icg  (.GATE(\u_bank_a.word_en[9] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[9] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[2].gen_word[1].u_tiehi  (.L_HI(\u_bank_a.gen_grp[2].gen_word[1].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[2].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[10] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[10][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[2].gen_word[2].u_icg  (.GATE(\u_bank_a.word_en[10] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[10] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[2].gen_word[2].u_tiehi  (.L_HI(\u_bank_a.gen_grp[2].gen_word[2].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[2].gen_word[3].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[11] ),
    .RESET_B(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[11][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[2].gen_word[3].u_icg  (.GATE(\u_bank_a.word_en[11] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[11] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[2].gen_word[3].u_tiehi  (.L_HI(\u_bank_a.gen_grp[2].gen_word[3].row_tie_hi ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[2].u_dec0  (.X(\u_bank_a.word_en[8] ),
    .A(\u_bank_a.blk_en[2] ),
    .B(\u_bank_a.waddr_n[1] ),
    .C(\u_bank_a.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[2].u_dec1  (.X(\u_bank_a.word_en[9] ),
    .A(\u_bank_a.blk_en[2] ),
    .B(\u_bank_a.waddr_n[1] ),
    .C(a_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[2].u_dec2  (.X(\u_bank_a.word_en[10] ),
    .A(\u_bank_a.blk_en[2] ),
    .B(a_waddr[1]),
    .C(\u_bank_a.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[2].u_dec3  (.X(\u_bank_a.word_en[11] ),
    .A(\u_bank_a.blk_en[2] ),
    .B(a_waddr[1]),
    .C(a_waddr[0]));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[0].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][0] ),
    .A1(\u_bank_a.mem_q[13][0] ),
    .A2(\u_bank_a.mem_q[14][0] ),
    .A3(\u_bank_a.mem_q[15][0] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][0] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[1].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][1] ),
    .A1(\u_bank_a.mem_q[13][1] ),
    .A2(\u_bank_a.mem_q[14][1] ),
    .A3(\u_bank_a.mem_q[15][1] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][1] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[2].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][2] ),
    .A1(\u_bank_a.mem_q[13][2] ),
    .A2(\u_bank_a.mem_q[14][2] ),
    .A3(\u_bank_a.mem_q[15][2] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][2] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[3].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][3] ),
    .A1(\u_bank_a.mem_q[13][3] ),
    .A2(\u_bank_a.mem_q[14][3] ),
    .A3(\u_bank_a.mem_q[15][3] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][3] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[4].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][4] ),
    .A1(\u_bank_a.mem_q[13][4] ),
    .A2(\u_bank_a.mem_q[14][4] ),
    .A3(\u_bank_a.mem_q[15][4] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][4] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[5].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][5] ),
    .A1(\u_bank_a.mem_q[13][5] ),
    .A2(\u_bank_a.mem_q[14][5] ),
    .A3(\u_bank_a.mem_q[15][5] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][5] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[6].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][6] ),
    .A1(\u_bank_a.mem_q[13][6] ),
    .A2(\u_bank_a.mem_q[14][6] ),
    .A3(\u_bank_a.mem_q[15][6] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][6] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[7].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][7] ),
    .A1(\u_bank_a.mem_q[13][7] ),
    .A2(\u_bank_a.mem_q[14][7] ),
    .A3(\u_bank_a.mem_q[15][7] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][7] ));
 sg13cmos5l_mux4_1 \u_bank_a.gen_grp[3].gen_gmux[8].u_mux  (.S0(a_raddr[0]),
    .A0(\u_bank_a.mem_q[12][8] ),
    .A1(\u_bank_a.mem_q[13][8] ),
    .A2(\u_bank_a.mem_q[14][8] ),
    .A3(\u_bank_a.mem_q[15][8] ),
    .S1(a_raddr[1]),
    .X(\u_bank_a.grp_q[3][8] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[0].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[12] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_a.mem_q[12][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[3].gen_word[0].u_icg  (.GATE(\u_bank_a.word_en[12] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[12] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[3].gen_word[0].u_tiehi  (.L_HI(\u_bank_a.gen_grp[3].gen_word[0].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[1].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[13] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_a.mem_q[13][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[3].gen_word[1].u_icg  (.GATE(\u_bank_a.word_en[13] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[13] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[3].gen_word[1].u_tiehi  (.L_HI(\u_bank_a.gen_grp[3].gen_word[1].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[2].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[14] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_a.mem_q[14][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[3].gen_word[2].u_icg  (.GATE(\u_bank_a.word_en[14] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[14] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[3].gen_word[2].u_tiehi  (.L_HI(\u_bank_a.gen_grp[3].gen_word[2].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[0].u_lat  (.D(\u_bank_a.wdata_dly[0] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[1].u_lat  (.D(\u_bank_a.wdata_dly[1] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[2].u_lat  (.D(\u_bank_a.wdata_dly[2] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[3].u_lat  (.D(\u_bank_a.wdata_dly[3] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[4].u_lat  (.D(\u_bank_a.wdata_dly[4] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[5].u_lat  (.D(\u_bank_a.wdata_dly[5] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[6].u_lat  (.D(\u_bank_a.wdata_dly[6] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[7].u_lat  (.D(\u_bank_a.wdata_dly[7] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_a.gen_grp[3].gen_word[3].gen_bit[8].u_lat  (.D(\u_bank_a.wdata_dly[8] ),
    .GATE(\u_bank_a.word_clk[15] ),
    .RESET_B(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_a.mem_q[15][8] ));
 sg13cmos5l_lgcp_1 \u_bank_a.gen_grp[3].gen_word[3].u_icg  (.GATE(\u_bank_a.word_en[15] ),
    .CLK(clk),
    .GCLK(\u_bank_a.word_clk[15] ));
 sg13cmos5l_tiehi \u_bank_a.gen_grp[3].gen_word[3].u_tiehi  (.L_HI(\u_bank_a.gen_grp[3].gen_word[3].row_tie_hi ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[3].u_dec0  (.X(\u_bank_a.word_en[12] ),
    .A(\u_bank_a.blk_en[3] ),
    .B(\u_bank_a.waddr_n[1] ),
    .C(\u_bank_a.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[3].u_dec1  (.X(\u_bank_a.word_en[13] ),
    .A(\u_bank_a.blk_en[3] ),
    .B(\u_bank_a.waddr_n[1] ),
    .C(a_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[3].u_dec2  (.X(\u_bank_a.word_en[14] ),
    .A(\u_bank_a.blk_en[3] ),
    .B(a_waddr[1]),
    .C(\u_bank_a.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_a.gen_grp[3].u_dec3  (.X(\u_bank_a.word_en[15] ),
    .A(\u_bank_a.blk_en[3] ),
    .B(a_waddr[1]),
    .C(a_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_a.u_blk_dec0  (.X(\u_bank_a.blk_en[0] ),
    .A(a_wen),
    .B(\u_bank_a.waddr_n[3] ),
    .C(\u_bank_a.waddr_n[2] ));
 sg13cmos5l_and3_1 \u_bank_a.u_blk_dec1  (.X(\u_bank_a.blk_en[1] ),
    .A(a_wen),
    .B(\u_bank_a.waddr_n[3] ),
    .C(a_waddr[2]));
 sg13cmos5l_and3_1 \u_bank_a.u_blk_dec2  (.X(\u_bank_a.blk_en[2] ),
    .A(a_wen),
    .B(a_waddr[3]),
    .C(\u_bank_a.waddr_n[2] ));
 sg13cmos5l_and3_1 \u_bank_a.u_blk_dec3  (.X(\u_bank_a.blk_en[3] ),
    .A(a_wen),
    .B(a_waddr[3]),
    .C(a_waddr[2]));
 sg13cmos5l_inv_1 \u_bank_a.u_inv_wa0  (.Y(\u_bank_a.waddr_n[0] ),
    .A(a_waddr[0]));
 sg13cmos5l_inv_1 \u_bank_a.u_inv_wa1  (.Y(\u_bank_a.waddr_n[1] ),
    .A(a_waddr[1]));
 sg13cmos5l_inv_1 \u_bank_a.u_inv_wa2  (.Y(\u_bank_a.waddr_n[2] ),
    .A(a_waddr[2]));
 sg13cmos5l_inv_1 \u_bank_a.u_inv_wa3  (.Y(\u_bank_a.waddr_n[3] ),
    .A(a_waddr[3]));
 sg13cmos5l_tiehi \u_bank_a.u_stage_tiehi  (.L_HI(\u_bank_a.stage_tie_hi ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[0].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][0] ),
    .A1(\u_bank_b.grp_q[1][0] ),
    .A2(\u_bank_b.grp_q[2][0] ),
    .A3(\u_bank_b.grp_q[3][0] ),
    .S1(b_raddr[3]),
    .X(b_rdata[0]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[0].u_hold  (.A(\u_bank_b.wdata_lat[0] ),
    .X(\u_bank_b.wdata_dly[0] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[0].u_stage  (.D(b_wdata[0]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[0] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[1].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][1] ),
    .A1(\u_bank_b.grp_q[1][1] ),
    .A2(\u_bank_b.grp_q[2][1] ),
    .A3(\u_bank_b.grp_q[3][1] ),
    .S1(b_raddr[3]),
    .X(b_rdata[1]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[1].u_hold  (.A(\u_bank_b.wdata_lat[1] ),
    .X(\u_bank_b.wdata_dly[1] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[1].u_stage  (.D(b_wdata[1]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[1] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[2].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][2] ),
    .A1(\u_bank_b.grp_q[1][2] ),
    .A2(\u_bank_b.grp_q[2][2] ),
    .A3(\u_bank_b.grp_q[3][2] ),
    .S1(b_raddr[3]),
    .X(b_rdata[2]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[2].u_hold  (.A(\u_bank_b.wdata_lat[2] ),
    .X(\u_bank_b.wdata_dly[2] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[2].u_stage  (.D(b_wdata[2]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[2] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[3].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][3] ),
    .A1(\u_bank_b.grp_q[1][3] ),
    .A2(\u_bank_b.grp_q[2][3] ),
    .A3(\u_bank_b.grp_q[3][3] ),
    .S1(b_raddr[3]),
    .X(b_rdata[3]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[3].u_hold  (.A(\u_bank_b.wdata_lat[3] ),
    .X(\u_bank_b.wdata_dly[3] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[3].u_stage  (.D(b_wdata[3]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[3] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[4].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][4] ),
    .A1(\u_bank_b.grp_q[1][4] ),
    .A2(\u_bank_b.grp_q[2][4] ),
    .A3(\u_bank_b.grp_q[3][4] ),
    .S1(b_raddr[3]),
    .X(b_rdata[4]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[4].u_hold  (.A(\u_bank_b.wdata_lat[4] ),
    .X(\u_bank_b.wdata_dly[4] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[4].u_stage  (.D(b_wdata[4]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[4] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[5].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][5] ),
    .A1(\u_bank_b.grp_q[1][5] ),
    .A2(\u_bank_b.grp_q[2][5] ),
    .A3(\u_bank_b.grp_q[3][5] ),
    .S1(b_raddr[3]),
    .X(b_rdata[5]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[5].u_hold  (.A(\u_bank_b.wdata_lat[5] ),
    .X(\u_bank_b.wdata_dly[5] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[5].u_stage  (.D(b_wdata[5]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[5] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[6].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][6] ),
    .A1(\u_bank_b.grp_q[1][6] ),
    .A2(\u_bank_b.grp_q[2][6] ),
    .A3(\u_bank_b.grp_q[3][6] ),
    .S1(b_raddr[3]),
    .X(b_rdata[6]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[6].u_hold  (.A(\u_bank_b.wdata_lat[6] ),
    .X(\u_bank_b.wdata_dly[6] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[6].u_stage  (.D(b_wdata[6]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[6] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[7].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][7] ),
    .A1(\u_bank_b.grp_q[1][7] ),
    .A2(\u_bank_b.grp_q[2][7] ),
    .A3(\u_bank_b.grp_q[3][7] ),
    .S1(b_raddr[3]),
    .X(b_rdata[7]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[7].u_hold  (.A(\u_bank_b.wdata_lat[7] ),
    .X(\u_bank_b.wdata_dly[7] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[7].u_stage  (.D(b_wdata[7]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[7] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_col[8].u_fmux  (.S0(b_raddr[2]),
    .A0(\u_bank_b.grp_q[0][8] ),
    .A1(\u_bank_b.grp_q[1][8] ),
    .A2(\u_bank_b.grp_q[2][8] ),
    .A3(\u_bank_b.grp_q[3][8] ),
    .S1(b_raddr[3]),
    .X(b_rdata[8]));
 sg13cmos5l_dlygate4sd3_1 \u_bank_b.gen_col[8].u_hold  (.A(\u_bank_b.wdata_lat[8] ),
    .X(\u_bank_b.wdata_dly[8] ));
 sg13cmos5l_dllrq_1 \u_bank_b.gen_col[8].u_stage  (.D(b_wdata[8]),
    .GATE_N(clk),
    .RESET_B(\u_bank_b.stage_tie_hi ),
    .Q(\u_bank_b.wdata_lat[8] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[0].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][0] ),
    .A1(\u_bank_b.mem_q[1][0] ),
    .A2(\u_bank_b.mem_q[2][0] ),
    .A3(\u_bank_b.mem_q[3][0] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][0] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[1].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][1] ),
    .A1(\u_bank_b.mem_q[1][1] ),
    .A2(\u_bank_b.mem_q[2][1] ),
    .A3(\u_bank_b.mem_q[3][1] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][1] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[2].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][2] ),
    .A1(\u_bank_b.mem_q[1][2] ),
    .A2(\u_bank_b.mem_q[2][2] ),
    .A3(\u_bank_b.mem_q[3][2] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][2] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[3].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][3] ),
    .A1(\u_bank_b.mem_q[1][3] ),
    .A2(\u_bank_b.mem_q[2][3] ),
    .A3(\u_bank_b.mem_q[3][3] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][3] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[4].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][4] ),
    .A1(\u_bank_b.mem_q[1][4] ),
    .A2(\u_bank_b.mem_q[2][4] ),
    .A3(\u_bank_b.mem_q[3][4] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][4] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[5].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][5] ),
    .A1(\u_bank_b.mem_q[1][5] ),
    .A2(\u_bank_b.mem_q[2][5] ),
    .A3(\u_bank_b.mem_q[3][5] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][5] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[6].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][6] ),
    .A1(\u_bank_b.mem_q[1][6] ),
    .A2(\u_bank_b.mem_q[2][6] ),
    .A3(\u_bank_b.mem_q[3][6] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][6] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[7].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][7] ),
    .A1(\u_bank_b.mem_q[1][7] ),
    .A2(\u_bank_b.mem_q[2][7] ),
    .A3(\u_bank_b.mem_q[3][7] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][7] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[0].gen_gmux[8].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[0][8] ),
    .A1(\u_bank_b.mem_q[1][8] ),
    .A2(\u_bank_b.mem_q[2][8] ),
    .A3(\u_bank_b.mem_q[3][8] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[0][8] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[0].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[0] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[0][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[0].gen_word[0].u_icg  (.GATE(\u_bank_b.word_en[0] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[0] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[0].gen_word[0].u_tiehi  (.L_HI(\u_bank_b.gen_grp[0].gen_word[0].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[1].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[1] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[1][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[0].gen_word[1].u_icg  (.GATE(\u_bank_b.word_en[1] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[1] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[0].gen_word[1].u_tiehi  (.L_HI(\u_bank_b.gen_grp[0].gen_word[1].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[2].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[2] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[2][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[0].gen_word[2].u_icg  (.GATE(\u_bank_b.word_en[2] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[2] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[0].gen_word[2].u_tiehi  (.L_HI(\u_bank_b.gen_grp[0].gen_word[2].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[0].gen_word[3].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[3] ),
    .RESET_B(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[3][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[0].gen_word[3].u_icg  (.GATE(\u_bank_b.word_en[3] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[3] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[0].gen_word[3].u_tiehi  (.L_HI(\u_bank_b.gen_grp[0].gen_word[3].row_tie_hi ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[0].u_dec0  (.X(\u_bank_b.word_en[0] ),
    .A(\u_bank_b.blk_en[0] ),
    .B(\u_bank_b.waddr_n[1] ),
    .C(\u_bank_b.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[0].u_dec1  (.X(\u_bank_b.word_en[1] ),
    .A(\u_bank_b.blk_en[0] ),
    .B(\u_bank_b.waddr_n[1] ),
    .C(b_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[0].u_dec2  (.X(\u_bank_b.word_en[2] ),
    .A(\u_bank_b.blk_en[0] ),
    .B(b_waddr[1]),
    .C(\u_bank_b.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[0].u_dec3  (.X(\u_bank_b.word_en[3] ),
    .A(\u_bank_b.blk_en[0] ),
    .B(b_waddr[1]),
    .C(b_waddr[0]));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[0].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][0] ),
    .A1(\u_bank_b.mem_q[5][0] ),
    .A2(\u_bank_b.mem_q[6][0] ),
    .A3(\u_bank_b.mem_q[7][0] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][0] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[1].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][1] ),
    .A1(\u_bank_b.mem_q[5][1] ),
    .A2(\u_bank_b.mem_q[6][1] ),
    .A3(\u_bank_b.mem_q[7][1] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][1] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[2].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][2] ),
    .A1(\u_bank_b.mem_q[5][2] ),
    .A2(\u_bank_b.mem_q[6][2] ),
    .A3(\u_bank_b.mem_q[7][2] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][2] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[3].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][3] ),
    .A1(\u_bank_b.mem_q[5][3] ),
    .A2(\u_bank_b.mem_q[6][3] ),
    .A3(\u_bank_b.mem_q[7][3] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][3] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[4].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][4] ),
    .A1(\u_bank_b.mem_q[5][4] ),
    .A2(\u_bank_b.mem_q[6][4] ),
    .A3(\u_bank_b.mem_q[7][4] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][4] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[5].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][5] ),
    .A1(\u_bank_b.mem_q[5][5] ),
    .A2(\u_bank_b.mem_q[6][5] ),
    .A3(\u_bank_b.mem_q[7][5] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][5] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[6].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][6] ),
    .A1(\u_bank_b.mem_q[5][6] ),
    .A2(\u_bank_b.mem_q[6][6] ),
    .A3(\u_bank_b.mem_q[7][6] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][6] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[7].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][7] ),
    .A1(\u_bank_b.mem_q[5][7] ),
    .A2(\u_bank_b.mem_q[6][7] ),
    .A3(\u_bank_b.mem_q[7][7] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][7] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[1].gen_gmux[8].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[4][8] ),
    .A1(\u_bank_b.mem_q[5][8] ),
    .A2(\u_bank_b.mem_q[6][8] ),
    .A3(\u_bank_b.mem_q[7][8] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[1][8] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[0].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[4] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[4][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[1].gen_word[0].u_icg  (.GATE(\u_bank_b.word_en[4] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[4] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[1].gen_word[0].u_tiehi  (.L_HI(\u_bank_b.gen_grp[1].gen_word[0].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[1].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[5] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[5][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[1].gen_word[1].u_icg  (.GATE(\u_bank_b.word_en[5] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[5] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[1].gen_word[1].u_tiehi  (.L_HI(\u_bank_b.gen_grp[1].gen_word[1].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[2].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[6] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[6][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[1].gen_word[2].u_icg  (.GATE(\u_bank_b.word_en[6] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[6] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[1].gen_word[2].u_tiehi  (.L_HI(\u_bank_b.gen_grp[1].gen_word[2].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[1].gen_word[3].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[7] ),
    .RESET_B(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[7][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[1].gen_word[3].u_icg  (.GATE(\u_bank_b.word_en[7] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[7] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[1].gen_word[3].u_tiehi  (.L_HI(\u_bank_b.gen_grp[1].gen_word[3].row_tie_hi ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[1].u_dec0  (.X(\u_bank_b.word_en[4] ),
    .A(\u_bank_b.blk_en[1] ),
    .B(\u_bank_b.waddr_n[1] ),
    .C(\u_bank_b.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[1].u_dec1  (.X(\u_bank_b.word_en[5] ),
    .A(\u_bank_b.blk_en[1] ),
    .B(\u_bank_b.waddr_n[1] ),
    .C(b_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[1].u_dec2  (.X(\u_bank_b.word_en[6] ),
    .A(\u_bank_b.blk_en[1] ),
    .B(b_waddr[1]),
    .C(\u_bank_b.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[1].u_dec3  (.X(\u_bank_b.word_en[7] ),
    .A(\u_bank_b.blk_en[1] ),
    .B(b_waddr[1]),
    .C(b_waddr[0]));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[0].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][0] ),
    .A1(\u_bank_b.mem_q[9][0] ),
    .A2(\u_bank_b.mem_q[10][0] ),
    .A3(\u_bank_b.mem_q[11][0] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][0] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[1].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][1] ),
    .A1(\u_bank_b.mem_q[9][1] ),
    .A2(\u_bank_b.mem_q[10][1] ),
    .A3(\u_bank_b.mem_q[11][1] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][1] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[2].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][2] ),
    .A1(\u_bank_b.mem_q[9][2] ),
    .A2(\u_bank_b.mem_q[10][2] ),
    .A3(\u_bank_b.mem_q[11][2] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][2] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[3].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][3] ),
    .A1(\u_bank_b.mem_q[9][3] ),
    .A2(\u_bank_b.mem_q[10][3] ),
    .A3(\u_bank_b.mem_q[11][3] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][3] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[4].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][4] ),
    .A1(\u_bank_b.mem_q[9][4] ),
    .A2(\u_bank_b.mem_q[10][4] ),
    .A3(\u_bank_b.mem_q[11][4] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][4] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[5].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][5] ),
    .A1(\u_bank_b.mem_q[9][5] ),
    .A2(\u_bank_b.mem_q[10][5] ),
    .A3(\u_bank_b.mem_q[11][5] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][5] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[6].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][6] ),
    .A1(\u_bank_b.mem_q[9][6] ),
    .A2(\u_bank_b.mem_q[10][6] ),
    .A3(\u_bank_b.mem_q[11][6] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][6] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[7].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][7] ),
    .A1(\u_bank_b.mem_q[9][7] ),
    .A2(\u_bank_b.mem_q[10][7] ),
    .A3(\u_bank_b.mem_q[11][7] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][7] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[2].gen_gmux[8].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[8][8] ),
    .A1(\u_bank_b.mem_q[9][8] ),
    .A2(\u_bank_b.mem_q[10][8] ),
    .A3(\u_bank_b.mem_q[11][8] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[2][8] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[0].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[8] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[8][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[2].gen_word[0].u_icg  (.GATE(\u_bank_b.word_en[8] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[8] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[2].gen_word[0].u_tiehi  (.L_HI(\u_bank_b.gen_grp[2].gen_word[0].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[1].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[9] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[9][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[2].gen_word[1].u_icg  (.GATE(\u_bank_b.word_en[9] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[9] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[2].gen_word[1].u_tiehi  (.L_HI(\u_bank_b.gen_grp[2].gen_word[1].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[2].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[10] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[10][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[2].gen_word[2].u_icg  (.GATE(\u_bank_b.word_en[10] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[10] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[2].gen_word[2].u_tiehi  (.L_HI(\u_bank_b.gen_grp[2].gen_word[2].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[2].gen_word[3].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[11] ),
    .RESET_B(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[11][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[2].gen_word[3].u_icg  (.GATE(\u_bank_b.word_en[11] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[11] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[2].gen_word[3].u_tiehi  (.L_HI(\u_bank_b.gen_grp[2].gen_word[3].row_tie_hi ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[2].u_dec0  (.X(\u_bank_b.word_en[8] ),
    .A(\u_bank_b.blk_en[2] ),
    .B(\u_bank_b.waddr_n[1] ),
    .C(\u_bank_b.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[2].u_dec1  (.X(\u_bank_b.word_en[9] ),
    .A(\u_bank_b.blk_en[2] ),
    .B(\u_bank_b.waddr_n[1] ),
    .C(b_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[2].u_dec2  (.X(\u_bank_b.word_en[10] ),
    .A(\u_bank_b.blk_en[2] ),
    .B(b_waddr[1]),
    .C(\u_bank_b.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[2].u_dec3  (.X(\u_bank_b.word_en[11] ),
    .A(\u_bank_b.blk_en[2] ),
    .B(b_waddr[1]),
    .C(b_waddr[0]));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[0].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][0] ),
    .A1(\u_bank_b.mem_q[13][0] ),
    .A2(\u_bank_b.mem_q[14][0] ),
    .A3(\u_bank_b.mem_q[15][0] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][0] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[1].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][1] ),
    .A1(\u_bank_b.mem_q[13][1] ),
    .A2(\u_bank_b.mem_q[14][1] ),
    .A3(\u_bank_b.mem_q[15][1] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][1] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[2].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][2] ),
    .A1(\u_bank_b.mem_q[13][2] ),
    .A2(\u_bank_b.mem_q[14][2] ),
    .A3(\u_bank_b.mem_q[15][2] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][2] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[3].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][3] ),
    .A1(\u_bank_b.mem_q[13][3] ),
    .A2(\u_bank_b.mem_q[14][3] ),
    .A3(\u_bank_b.mem_q[15][3] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][3] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[4].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][4] ),
    .A1(\u_bank_b.mem_q[13][4] ),
    .A2(\u_bank_b.mem_q[14][4] ),
    .A3(\u_bank_b.mem_q[15][4] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][4] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[5].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][5] ),
    .A1(\u_bank_b.mem_q[13][5] ),
    .A2(\u_bank_b.mem_q[14][5] ),
    .A3(\u_bank_b.mem_q[15][5] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][5] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[6].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][6] ),
    .A1(\u_bank_b.mem_q[13][6] ),
    .A2(\u_bank_b.mem_q[14][6] ),
    .A3(\u_bank_b.mem_q[15][6] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][6] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[7].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][7] ),
    .A1(\u_bank_b.mem_q[13][7] ),
    .A2(\u_bank_b.mem_q[14][7] ),
    .A3(\u_bank_b.mem_q[15][7] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][7] ));
 sg13cmos5l_mux4_1 \u_bank_b.gen_grp[3].gen_gmux[8].u_mux  (.S0(b_raddr[0]),
    .A0(\u_bank_b.mem_q[12][8] ),
    .A1(\u_bank_b.mem_q[13][8] ),
    .A2(\u_bank_b.mem_q[14][8] ),
    .A3(\u_bank_b.mem_q[15][8] ),
    .S1(b_raddr[1]),
    .X(\u_bank_b.grp_q[3][8] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[0].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[12] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ),
    .Q(\u_bank_b.mem_q[12][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[3].gen_word[0].u_icg  (.GATE(\u_bank_b.word_en[12] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[12] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[3].gen_word[0].u_tiehi  (.L_HI(\u_bank_b.gen_grp[3].gen_word[0].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[1].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[13] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ),
    .Q(\u_bank_b.mem_q[13][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[3].gen_word[1].u_icg  (.GATE(\u_bank_b.word_en[13] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[13] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[3].gen_word[1].u_tiehi  (.L_HI(\u_bank_b.gen_grp[3].gen_word[1].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[2].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[14] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ),
    .Q(\u_bank_b.mem_q[14][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[3].gen_word[2].u_icg  (.GATE(\u_bank_b.word_en[14] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[14] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[3].gen_word[2].u_tiehi  (.L_HI(\u_bank_b.gen_grp[3].gen_word[2].row_tie_hi ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[0].u_lat  (.D(\u_bank_b.wdata_dly[0] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][0] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[1].u_lat  (.D(\u_bank_b.wdata_dly[1] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][1] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[2].u_lat  (.D(\u_bank_b.wdata_dly[2] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][2] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[3].u_lat  (.D(\u_bank_b.wdata_dly[3] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][3] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[4].u_lat  (.D(\u_bank_b.wdata_dly[4] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][4] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[5].u_lat  (.D(\u_bank_b.wdata_dly[5] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][5] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[6].u_lat  (.D(\u_bank_b.wdata_dly[6] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][6] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[7].u_lat  (.D(\u_bank_b.wdata_dly[7] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][7] ));
 sg13cmos5l_dlhrq_1 \u_bank_b.gen_grp[3].gen_word[3].gen_bit[8].u_lat  (.D(\u_bank_b.wdata_dly[8] ),
    .GATE(\u_bank_b.word_clk[15] ),
    .RESET_B(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ),
    .Q(\u_bank_b.mem_q[15][8] ));
 sg13cmos5l_lgcp_1 \u_bank_b.gen_grp[3].gen_word[3].u_icg  (.GATE(\u_bank_b.word_en[15] ),
    .CLK(clk),
    .GCLK(\u_bank_b.word_clk[15] ));
 sg13cmos5l_tiehi \u_bank_b.gen_grp[3].gen_word[3].u_tiehi  (.L_HI(\u_bank_b.gen_grp[3].gen_word[3].row_tie_hi ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[3].u_dec0  (.X(\u_bank_b.word_en[12] ),
    .A(\u_bank_b.blk_en[3] ),
    .B(\u_bank_b.waddr_n[1] ),
    .C(\u_bank_b.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[3].u_dec1  (.X(\u_bank_b.word_en[13] ),
    .A(\u_bank_b.blk_en[3] ),
    .B(\u_bank_b.waddr_n[1] ),
    .C(b_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[3].u_dec2  (.X(\u_bank_b.word_en[14] ),
    .A(\u_bank_b.blk_en[3] ),
    .B(b_waddr[1]),
    .C(\u_bank_b.waddr_n[0] ));
 sg13cmos5l_and3_1 \u_bank_b.gen_grp[3].u_dec3  (.X(\u_bank_b.word_en[15] ),
    .A(\u_bank_b.blk_en[3] ),
    .B(b_waddr[1]),
    .C(b_waddr[0]));
 sg13cmos5l_and3_1 \u_bank_b.u_blk_dec0  (.X(\u_bank_b.blk_en[0] ),
    .A(b_wen),
    .B(\u_bank_b.waddr_n[3] ),
    .C(\u_bank_b.waddr_n[2] ));
 sg13cmos5l_and3_1 \u_bank_b.u_blk_dec1  (.X(\u_bank_b.blk_en[1] ),
    .A(b_wen),
    .B(\u_bank_b.waddr_n[3] ),
    .C(b_waddr[2]));
 sg13cmos5l_and3_1 \u_bank_b.u_blk_dec2  (.X(\u_bank_b.blk_en[2] ),
    .A(b_wen),
    .B(b_waddr[3]),
    .C(\u_bank_b.waddr_n[2] ));
 sg13cmos5l_and3_1 \u_bank_b.u_blk_dec3  (.X(\u_bank_b.blk_en[3] ),
    .A(b_wen),
    .B(b_waddr[3]),
    .C(b_waddr[2]));
 sg13cmos5l_inv_1 \u_bank_b.u_inv_wa0  (.Y(\u_bank_b.waddr_n[0] ),
    .A(b_waddr[0]));
 sg13cmos5l_inv_1 \u_bank_b.u_inv_wa1  (.Y(\u_bank_b.waddr_n[1] ),
    .A(b_waddr[1]));
 sg13cmos5l_inv_1 \u_bank_b.u_inv_wa2  (.Y(\u_bank_b.waddr_n[2] ),
    .A(b_waddr[2]));
 sg13cmos5l_inv_1 \u_bank_b.u_inv_wa3  (.Y(\u_bank_b.waddr_n[3] ),
    .A(b_waddr[3]));
 sg13cmos5l_tiehi \u_bank_b.u_stage_tiehi  (.L_HI(\u_bank_b.stage_tie_hi ));
endmodule
