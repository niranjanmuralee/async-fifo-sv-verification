//-----------------------------------------------------
// Dual-clock driver: independent write and read threads,
// clocking-block drives, back-to-back capable, with an
// option to deliberately attempt overflow / underflow.
//-----------------------------------------------------
class driver;

  virtual intf.DRV vif;
  mailbox          gen2wr;
  mailbox          gen2rd;

  // 1 = wait while full/empty (legal traffic)
  // 0 = keep driving anyway (overflow / underflow attempts)
  bit honor_full  = 1'b1;
  bit honor_empty = 1'b1;

  int wr_sent;
  int rd_sent;

  protected bit    wr_have, wr_driving, rd_have, rd_driving;
  protected int    wr_gap,  rd_gap;
  protected data_t wr_cur;

  function new(virtual intf.DRV vif, mailbox gen2wr, mailbox gen2rd);
    this.vif    = vif;
    this.gen2wr = gen2wr;
    this.gen2rd = gen2rd;
  endfunction

  function void clear_counts();
    wr_sent = 0;
    rd_sent = 0;
  endfunction

  // Drop everything queued and return both threads to idle
  function void flush();
    transaction t;
    while (gen2wr.try_get(t));
    while (gen2rd.try_get(t));
    wr_have = 0; wr_driving = 0;
    rd_have = 0; rd_driving = 0;
  endfunction

  task reset();
    $display("[%0t] [ DRIVER ] ----- Reset Started -----", $time);
    vif.wr_rst_n <= 1'b0;
    vif.rd_rst_n <= 1'b0;
    vif.wr_cb.wr_en   <= 1'b0;
    vif.wr_cb.wr_data <= '0;
    vif.rd_cb.rd_en   <= 1'b0;
    repeat (3) @(vif.wr_cb);
    repeat (3) @(vif.rd_cb);
    @(vif.wr_cb); #2 vif.wr_rst_n <= 1'b1;   // release away from the clock edge
    @(vif.rd_cb); #2 vif.rd_rst_n <= 1'b1;
    repeat (2) @(vif.wr_cb);
    repeat (2) @(vif.rd_cb);
    $display("[%0t] [ DRIVER ] ----- Reset Ended   -----", $time);
  endtask

  task main();
    fork
      wr_thread();
      rd_thread();
    join_none
  endtask

  // One iteration per wr_clk edge
  task wr_thread();
    transaction t;
    forever begin
      @(vif.wr_cb);
      // 1. outcome of the value presented at THIS edge (full sampled = what the DUT saw)
      if (wr_driving) begin
        if (!honor_full || !vif.wr_cb.full) begin
          wr_have = 0;
          wr_sent++;
        end
        wr_driving = 0;
      end
      // 2. next operation
      if (!wr_have && gen2wr.try_get(t)) begin
        wr_have = 1;
        wr_gap  = t.gap;
        wr_cur  = t.data;
      end
      // 3. drive for the NEXT edge
      if (wr_have && wr_gap > 0) begin
        wr_gap--;
        vif.wr_cb.wr_en   <= 1'b0;
        vif.wr_cb.wr_data <= '0;
      end else if (wr_have && !(honor_full && vif.wr_cb.full)) begin
        vif.wr_cb.wr_en   <= 1'b1;
        vif.wr_cb.wr_data <= wr_cur;
        wr_driving = 1;
      end else begin
        vif.wr_cb.wr_en   <= 1'b0;
        vif.wr_cb.wr_data <= '0;
      end
    end
  endtask

  // One iteration per rd_clk edge
  task rd_thread();
    transaction t;
    forever begin
      @(vif.rd_cb);
      if (rd_driving) begin
        if (!honor_empty || !vif.rd_cb.empty) begin
          rd_have = 0;
          rd_sent++;
        end
        rd_driving = 0;
      end
      if (!rd_have && gen2rd.try_get(t)) begin
        rd_have = 1;
        rd_gap  = t.gap;
      end
      if (rd_have && rd_gap > 0) begin
        rd_gap--;
        vif.rd_cb.rd_en <= 1'b0;
      end else if (rd_have && !(honor_empty && vif.rd_cb.empty)) begin
        vif.rd_cb.rd_en <= 1'b1;
        rd_driving = 1;
      end else begin
        vif.rd_cb.rd_en <= 1'b0;
      end
    end
  endtask

endclass
