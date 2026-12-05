//-----------------------------------------------------
// Top Testbench Module
//-----------------------------------------------------
`include "interface.sv"
`include "fifo_pkg.sv"
`include "checkers.sv"
`include "test.sv"

module testbench;

  logic wr_clk;
  logic rd_clk;

  intf #(.DATA_WIDTH(8)) fifo_if (
    .wr_clk(wr_clk),
    .rd_clk(rd_clk)
  );

  // Half-periods come from the interface so tests can change the ratio
  // (default 5 ns / 8 ns = 100 MHz write, 62.5 MHz read)
  initial begin
    wr_clk = 1'b0;
    forever #(fifo_if.wr_half) wr_clk = ~wr_clk;
  end

  initial begin
    rd_clk = 1'b0;
    forever #(fifo_if.rd_half) rd_clk = ~rd_clk;
  end

  async_fifo #(
    .DATA_WIDTH(8),
    .ADDR_SIZE(4)
  ) dut (
    .wr_clk  (fifo_if.wr_clk),
    .wr_rst_n(fifo_if.wr_rst_n),
    .wr_en   (fifo_if.wr_en),
    .wr_data (fifo_if.wr_data),
    .full    (fifo_if.full),
    .rd_clk  (fifo_if.rd_clk),
    .rd_rst_n(fifo_if.rd_rst_n),
    .rd_en   (fifo_if.rd_en),
    .rd_data (fifo_if.rd_data),
    .empty   (fifo_if.empty)
  );

  test t0(fifo_if);

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, testbench);
  end

endmodule
