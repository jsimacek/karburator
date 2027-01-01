(* blackbox *)
module core_pair (
    input  wire        clk,
    output wire [1:0]  out_tx_d,
    output wire [1:0]  out_side0,
    output wire [1:0]  out_side1,
    output wire [1:0]  out_oe,

    input  wire        rst_n_in,
    output wire        rst_n_out,
    input  wire [1:0]  pair_id_in,
    output wire [1:0]  pair_id_out,
    input  wire        ts_tick_in,
    output wire        ts_tick_out,
    input  wire        ts_clr_in,
    output wire        ts_clr_out,
    input  wire [9:0]  pad_in,
    output wire [9:0]  pad_out,
    input  wire [6:0]  host_addr_in,
    output wire [6:0]  host_addr_out,
    input  wire [8:0]  host_wdata_in,
    output wire [8:0]  host_wdata_out,
    input  wire [2:0]  host_core_sel_in,
    output wire [2:0]  host_core_sel_out,
    input  wire [3:0]  host_op_in,
    output wire [3:0]  host_op_out,

    input  wire [8:0]  host_rdata_in,
    output wire [8:0]  host_rdata_out,
    input  wire        irq_in,
    output wire        irq_out,
    input  wire        sel_tx_full_in,
    output wire        sel_tx_full_out,
    input  wire        sel_rx_feof_in,
    output wire        sel_rx_feof_out
);
endmodule
