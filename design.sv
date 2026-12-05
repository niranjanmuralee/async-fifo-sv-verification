//-----------------------------------------------------
// Dual Clock Domain Asynchronous FIFO Design
//-----------------------------------------------------
module async_fifo #(
  parameter int DATA_WIDTH = 8,
  parameter int ADDR_SIZE  = 4
)(
  input  logic                  wr_clk,
  input  logic                  wr_rst_n,
  input  logic                  wr_en,
  input  logic [DATA_WIDTH-1:0] wr_data,
  output logic                  full,

  input  logic                  rd_clk,
  input  logic                  rd_rst_n,
  input  logic                  rd_en,
  output logic [DATA_WIDTH-1:0] rd_data,
  output logic                  empty
);

  localparam int DEPTH = 1 << ADDR_SIZE;

  logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

  logic [ADDR_SIZE:0] wr_ptr_bin, wr_ptr_bin_next;
  logic [ADDR_SIZE:0] wr_ptr_gray, wr_ptr_gray_next;
  logic [ADDR_SIZE:0] wr_ptr_gray_s1, wr_ptr_gray_sync;

  logic [ADDR_SIZE:0] rd_ptr_bin, rd_ptr_bin_next;
  logic [ADDR_SIZE:0] rd_ptr_gray, rd_ptr_gray_next;
  logic [ADDR_SIZE:0] rd_ptr_gray_s1, rd_ptr_gray_sync;

  logic wr_accept;
  logic rd_accept;
  logic full_next;
  logic empty_next;

  assign wr_accept = wr_en && !full;
  assign rd_accept = rd_en && !empty;

  // Binary next-state and binary-to-Gray conversion
  assign wr_ptr_bin_next  = wr_ptr_bin + (wr_accept ? 1'b1 : 1'b0);
  assign wr_ptr_gray_next = wr_ptr_bin_next ^ (wr_ptr_bin_next >> 1);

  assign rd_ptr_bin_next  = rd_ptr_bin + (rd_accept ? 1'b1 : 1'b0);
  assign rd_ptr_gray_next = rd_ptr_bin_next ^ (rd_ptr_bin_next >> 1);

  // Full condition in write clock domain
  assign full_next = (wr_ptr_gray_next == {~rd_ptr_gray_sync[ADDR_SIZE:ADDR_SIZE-1],
                                            rd_ptr_gray_sync[ADDR_SIZE-2:0]});

  // Empty condition in read clock domain
  assign empty_next = (rd_ptr_gray_next == wr_ptr_gray_sync);

  //---------------------------------------------------
  // Write Clock Domain
  //---------------------------------------------------
  always_ff @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
      wr_ptr_bin  <= '0;
      wr_ptr_gray <= '0;
      full        <= 1'b0;
    end else begin
      wr_ptr_bin  <= wr_ptr_bin_next;
      wr_ptr_gray <= wr_ptr_gray_next;
      full        <= full_next;
    end
  end

  always_ff @(posedge wr_clk) begin
    if (wr_accept) begin
      mem[wr_ptr_bin[ADDR_SIZE-1:0]] <= wr_data;
    end
  end

  // Synchronize read Gray pointer into write clock domain
  always_ff @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
      rd_ptr_gray_s1   <= '0;
      rd_ptr_gray_sync <= '0;
    end else begin
      rd_ptr_gray_s1   <= rd_ptr_gray;
      rd_ptr_gray_sync <= rd_ptr_gray_s1;
    end
  end

  //---------------------------------------------------
  // Read Clock Domain
  //---------------------------------------------------
  always_ff @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
      rd_ptr_bin  <= '0;
      rd_ptr_gray <= '0;
      empty       <= 1'b1;
    end else begin
      rd_ptr_bin  <= rd_ptr_bin_next;
      rd_ptr_gray <= rd_ptr_gray_next;
      empty       <= empty_next;
    end
  end

  always_ff @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
      rd_data <= '0;
    end else if (rd_accept) begin
      rd_data <= mem[rd_ptr_bin[ADDR_SIZE-1:0]];
    end
  end

  // Synchronize write Gray pointer into read clock domain
  always_ff @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
      wr_ptr_gray_s1   <= '0;
      wr_ptr_gray_sync <= '0;
    end else begin
      wr_ptr_gray_s1   <= wr_ptr_gray;
      wr_ptr_gray_sync <= wr_ptr_gray_s1;
    end
  end

endmodule
