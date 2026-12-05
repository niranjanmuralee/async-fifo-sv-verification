//-----------------------------------------------------
// Scoreboard: reference model fed ONLY by the monitors
//-----------------------------------------------------
class scoreboard;

  mailbox   wr_mon2scb;
  mailbox   rd_mon2scb;
  semaphore sem;                    // guards the shared model state
  fifo_cov  cov;

  data_t       exp_queue[$];        // reference FIFO
  int unsigned hist[data_t];        // associative array: reads per data value

  int  item_idx, pass_count, fail_count, flag_checks;
  int  wr_epoch, rd_epoch;          // accepted ops since last reset
  time last_wr_t, last_rd_t;
  bit  seen_wr, seen_rd;
  bit  verbose;

  function new(mailbox wr_mon2scb, mailbox rd_mon2scb);
    this.wr_mon2scb = wr_mon2scb;
    this.rd_mon2scb = rd_mon2scb;
    sem = new(1);
    cov = new();
  endfunction

  function int pending();
    return exp_queue.size();
  endfunction

  // Clear the model after a DUT reset
  function void flush();
    transaction t;
    exp_queue.delete();
    wr_epoch = 0;
    rd_epoch = 0;
    seen_wr  = 0;
    seen_rd  = 0;
    while (wr_mon2scb.try_get(t));
    while (rd_mon2scb.try_get(t));
  endfunction

  task collect_expected();
    transaction t;
    bit overlap;
    forever begin
      wr_mon2scb.get(t);
      sem.get(1);
      exp_queue.push_back(t.data);
      wr_epoch++;
      overlap   = seen_rd && (($time - last_rd_t) < 40);
      last_wr_t = $time;
      seen_wr   = 1;
      cov.sample_wr(t.data, exp_queue.size(), wr_epoch, overlap);
      sem.put(1);
    end
  endtask

  task check_observed();
    transaction t;
    data_t      exp_data;
    bit         overlap;
    forever begin
      rd_mon2scb.get(t);
      sem.get(1);
      if (exp_queue.size() == 0) begin
        fail_count++;
        $error("[%0t] [ ITEM #%0d ] FAIL | Read 0x%0h but reference FIFO is empty",
               $time, item_idx, t.data);
      end else begin
        exp_data = exp_queue.pop_front();
        if (t.data === exp_data) begin
          pass_count++;
          if (verbose)
            $display("[%0t] [ ITEM #%0d ] PASS | Expected = 0x%0h | Actual = 0x%0h",
                     $time, item_idx, exp_data, t.data);
        end else begin
          fail_count++;
          $error("[%0t] [ ITEM #%0d ] FAIL | Expected = 0x%0h | Actual = 0x%0h",
                 $time, item_idx, exp_data, t.data);
        end
      end
      if (hist.exists(t.data)) hist[t.data]++; else hist[t.data] = 1;
      rd_epoch++;
      overlap   = seen_wr && (($time - last_wr_t) < 40);
      last_rd_t = $time;
      seen_rd   = 1;
      cov.sample_rd(t.data, exp_queue.size(), rd_epoch, overlap);
      item_idx++;
      sem.put(1);
    end
  endtask

  task main();
    fork
      collect_expected();
      check_observed();
    join_none
  endtask

  // Call only when the DUT has been quiet long enough for the
  // synchronizers to settle: then BOTH flags must be exact.
  function void check_flags(logic full, logic empty, string tag);
    int occ;
    bit exp_full, exp_empty;
    occ       = exp_queue.size();
    exp_full  = (occ == DEPTH);
    exp_empty = (occ == 0);
    flag_checks++;
    if (full !== exp_full || empty !== exp_empty) begin
      fail_count++;
      $error("[%0t] [ FLAGS ] FAIL (%s): occupancy=%0d expected full=%0b empty=%0b, DUT full=%0b empty=%0b",
             $time, tag, occ, exp_full, exp_empty, full, empty);
    end else if (verbose) begin
      $display("[%0t] [ FLAGS ] PASS (%s): occupancy=%0d full=%0b empty=%0b",
               $time, tag, occ, full, empty);
    end
  endfunction

  function void report();
    $display("============================================================");
    $display("[ SUMMARY ] Reads checked = %0d | PASS = %0d | FAIL = %0d | Flag checks = %0d | Pending = %0d",
             item_idx, pass_count, fail_count, flag_checks, exp_queue.size());
    $display("[ SUMMARY ] Distinct data values read = %0d", hist.num());
    $display("============================================================");
  endfunction

endclass
