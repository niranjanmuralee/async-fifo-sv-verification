//-----------------------------------------------------
// Verification environment
//-----------------------------------------------------
class environment;

  generator  gen;
  driver     drv;
  wr_monitor wmon;
  rd_monitor rmon;
  scoreboard scb;

  mailbox gen2wr, gen2rd, wmon2scb, rmon2scb;
  virtual intf vif;

  string results[$];

  function new(virtual intf vif);
    this.vif = vif;
    gen2wr   = new();
    gen2rd   = new();
    wmon2scb = new();
    rmon2scb = new();
    gen  = new(gen2wr, gen2rd);
    drv  = new(vif, gen2wr, gen2rd);
    wmon = new(vif, wmon2scb);
    rmon = new(vif, rmon2scb);
    scb  = new(wmon2scb, rmon2scb);
  endfunction

  // Start the permanent threads once
  task start();
    fork
      drv.main();
      wmon.main();
      rmon.main();
      scb.main();
    join_none
  endtask

  task set_clocks(int wh, int rh);
    vif.wr_half = wh;
    vif.rd_half = rh;
    scb.cov.sample_ratio(wh, rh);
    $display("[%0t] [ ENV ] clocks: wr half-period=%0d ns, rd half-period=%0d ns", $time, wh, rh);
  endtask

  // Let both synchronizers and registered flags settle
  task settle();
    repeat (10) @(posedge vif.wr_clk);
    repeat (10) @(posedge vif.rd_clk);
  endtask

  task apply_reset();
    drv.flush();
    drv.reset();
    scb.flush();
    settle();
    scb.check_flags(vif.full, vif.empty, "after reset");
  endtask

  // Queue traffic without waiting for it
  task start_traffic(int nw, int nr, bit hf = 1'b1, bit he = 1'b1);
    drv.honor_full  = hf;
    drv.honor_empty = he;
    drv.clear_counts();
    gen.run(nw, nr);
  endtask

  // Send nw writes and nr reads concurrently, wait for completion,
  // let the DUT settle, then check the flags against the model.
  task run_traffic(int nw, int nr, bit hf = 1'b1, bit he = 1'b1, int timeout = 200000);
    bit timed_out;
    timed_out = 0;
    start_traffic(nw, nr, hf, he);
    fork
      begin
        fork
          wait (drv.wr_sent >= nw && drv.rd_sent >= nr);
          begin #(timeout); timed_out = 1; end
        join_any
        disable fork;
      end
    join
    if (timed_out) begin
      scb.fail_count++;
      $error("[%0t] [ ENV ] TIMEOUT: wr_sent=%0d/%0d rd_sent=%0d/%0d",
             $time, drv.wr_sent, nw, drv.rd_sent, nr);
      drv.flush();
    end
    settle();
    scb.check_flags(vif.full, vif.empty,
                    $sformatf("after nw=%0d nr=%0d honor_full=%0b honor_empty=%0b", nw, nr, hf, he));
  endtask

  // Read out everything the model still expects
  task drain();
    int n;
    n = scb.pending();
    if (n > 0) run_traffic(0, n, 1'b1, 1'b1);
  endtask

  function void end_of_test(string name);
    if (scb.pending() != 0) begin
      scb.fail_count++;
      $error("[ ENV ] %s: %0d written items were never read", name, scb.pending());
    end
  endfunction

  function void final_report();
    bit ok;
    $display("");
    $display("==================== FINAL REPORT ====================");
    foreach (results[i]) $display("[ RESULT ] %s", results[i]);
    scb.report();
    scb.cov.report();
    vif.report_cov();
    ok = (scb.fail_count == 0) && (vif.sva_fails == 0) && (scb.item_idx > 0);
    if (ok) $display("*** OVERALL RESULT: PASS ***");
    else    $display("*** OVERALL RESULT: FAIL *** (fail_count=%0d, sva_fails=%0d)",
                     scb.fail_count, vif.sva_fails);
    $display("======================================================");
  endfunction

endclass
