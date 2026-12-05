//-----------------------------------------------------
// Write monitor: records what the DUT actually ACCEPTED
// (wr_en && !full, out of reset). The scoreboard's expected
// data comes from here, not from the generator.
//-----------------------------------------------------
class wr_monitor;

  virtual intf.MON vif;
  mailbox          mon2scb;

  function new(virtual intf.MON vif, mailbox mon2scb);
    this.vif     = vif;
    this.mon2scb = mon2scb;
  endfunction

  task main();
    transaction t;
    forever begin
      @(vif.wr_mon_cb);
      if (vif.wr_mon_cb.wr_rst_n === 1'b1 &&
          vif.wr_mon_cb.wr_en    === 1'b1 &&
          vif.wr_mon_cb.full     === 1'b0) begin
        t      = new();
        t.op   = OP_WRITE;
        t.data = vif.wr_mon_cb.wr_data;
        mon2scb.put(t);
      end
    end
  endtask

endclass

//-----------------------------------------------------
// Read monitor: a read accepted at edge N (rd_en && !empty)
// returns its data on rd_data after edge N, so the data is
// sampled at edge N+1.
//-----------------------------------------------------
class rd_monitor;

  virtual intf.MON vif;
  mailbox          mon2scb;

  function new(virtual intf.MON vif, mailbox mon2scb);
    this.vif     = vif;
    this.mon2scb = mon2scb;
  endfunction

  task main();
    transaction t;
    bit pending;
    pending = 0;
    forever begin
      @(vif.rd_mon_cb);
      if (vif.rd_mon_cb.rd_rst_n !== 1'b1) begin
        pending = 0;                         // reset kills any in-flight read
      end else begin
        if (pending) begin
          t      = new();
          t.op   = OP_READ;
          t.data = vif.rd_mon_cb.rd_data;
          mon2scb.put(t);
          pending = 0;
        end
        if (vif.rd_mon_cb.rd_en === 1'b1 && vif.rd_mon_cb.empty === 1'b0)
          pending = 1;
      end
    end
  endtask

endclass
