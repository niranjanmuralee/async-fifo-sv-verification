//-----------------------------------------------------
// Checker bound into the DUT: Gray-code pointers may
// only change by one bit per clock.
//-----------------------------------------------------
module gray_chk #(parameter int W = 5) (
  input logic         clk,
  input logic         rst_n,
  input logic [W-1:0] ptr_gray
);
  property p_one_bit;
    @(posedge clk) disable iff (!rst_n)
    $countones(ptr_gray ^ $past(ptr_gray)) <= 1;
  endproperty
  a_one_bit: assert property (p_one_bit)
    else $error("[%0t] [ SVA ] Gray pointer changed by more than one bit!", $time);
endmodule

bind async_fifo gray_chk #(.W(ADDR_SIZE+1)) u_wr_gray_chk (
  .clk(wr_clk), .rst_n(wr_rst_n), .ptr_gray(wr_ptr_gray));

bind async_fifo gray_chk #(.W(ADDR_SIZE+1)) u_rd_gray_chk (
  .clk(rd_clk), .rst_n(rd_rst_n), .ptr_gray(rd_ptr_gray));
