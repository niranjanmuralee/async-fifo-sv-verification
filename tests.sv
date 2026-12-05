//-----------------------------------------------------
// Tests: virtual base class + derived tests (polymorphism)
//-----------------------------------------------------
virtual class base_test;

  environment env;
  string      name;

  function new(environment env, string name);
    this.env  = env;
    this.name = name;
  endfunction

  pure virtual task body();

  task run();
    int f0;
    f0 = env.scb.fail_count;
    $display("\n[ TEST ] ===== %s : START =====", name);
    env.gen.blueprint = new();
    env.set_clocks(DEF_WR_HALF, DEF_RD_HALF);
    env.apply_reset();
    body();
    env.drain();
    env.end_of_test(name);
    if (env.scb.fail_count == f0) env.results.push_back($sformatf("PASS  %s", name));
    else                          env.results.push_back($sformatf("FAIL  %s", name));
    $display("[ TEST ] ===== %s : %s =====", name,
             (env.scb.fail_count == f0) ? "PASS" : "FAIL");
  endtask

endclass

// 1. Random concurrent reads and writes, random gaps
class test_concurrent_random extends base_test;
  function new(environment env);
    super.new(env, "concurrent_random");
  endfunction
  virtual task body();
    env.run_traffic(300, 300);
  endtask
endclass

// 2. Fill exactly to FULL, attempt overflow, then read everything back
class test_fill_overflow extends base_test;
  function new(environment env);
    super.new(env, "fill_overflow");
  endfunction
  virtual task body();
    burst_trans b = new();
    env.gen.blueprint = b;
    env.run_traffic(DEPTH, 0);              // fill, flags must show full
    env.run_traffic(5, 0, 1'b0, 1'b1);      // 5 writes while full (overflow attempts)
    env.run_traffic(0, DEPTH);              // data must still be the first DEPTH values
  endtask
endclass

// 3. Occupancy levels, then underflow attempts on an empty FIFO
class test_drain_underflow extends base_test;
  function new(environment env);
    super.new(env, "drain_underflow");
  endfunction
  virtual task body();
    env.run_traffic(1, 0);                  // occupancy 1
    env.run_traffic(0, 1);                  // back to empty
    env.run_traffic(DEPTH/2, 0);            // half full
    env.run_traffic(0, DEPTH/2);            // empty again
    env.run_traffic(0, 5, 1'b1, 1'b0);      // 5 reads while empty (underflow attempts)
    env.run_traffic(DEPTH-1, 0);            // almost full
  endtask
endclass

// 4. Long back-to-back traffic, pointers wrap several times
class test_burst_wrap extends base_test;
  function new(environment env);
    super.new(env, "burst_wrap");
  endfunction
  virtual task body();
    burst_trans b = new();
    env.gen.blueprint = b;
    env.run_traffic(4*DEPTH, 4*DEPTH);
  endtask
endclass

// 5. Write clock much faster than read clock (FIFO runs full)
class test_wr_fast_rd_slow extends base_test;
  function new(environment env);
    super.new(env, "wr_fast_rd_slow");
  endfunction
  virtual task body();
    burst_trans b = new();
    env.gen.blueprint = b;
    env.set_clocks(3, 11);
    env.run_traffic(200, 200);
  endtask
endclass

// 6. Read clock much faster than write clock (FIFO runs empty), sparse traffic
class test_rd_fast_wr_slow extends base_test;
  function new(environment env);
    super.new(env, "rd_fast_wr_slow");
  endfunction
  virtual task body();
    slow_trans s = new();
    env.gen.blueprint = s;
    env.set_clocks(11, 3);
    env.run_traffic(60, 60);
  endtask
endclass

// 7. Equal frequency, edges coincide
class test_equal_clocks extends base_test;
  function new(environment env);
    super.new(env, "equal_clocks");
  endfunction
  virtual task body();
    env.set_clocks(5, 5);
    env.run_traffic(200, 200);
  endtask
endclass

// 8. Corner data values only
class test_corner_data extends base_test;
  function new(environment env);
    super.new(env, "corner_data");
  endfunction
  virtual task body();
    corner_trans c = new();
    env.gen.blueprint = c;
    env.run_traffic(100, 100);
  endtask
endclass

// 9. Reset in the middle of live traffic, then check recovery
class test_mid_reset extends base_test;
  function new(environment env);
    super.new(env, "mid_reset");
  endfunction
  virtual task body();
    env.start_traffic(200, 200);
    #400;
    $display("[%0t] [ TEST ] asserting reset in the middle of traffic", $time);
    env.apply_reset();                      // flushes driver + model, checks empty/not full
    env.run_traffic(DEPTH/2, DEPTH/2);      // FIFO must work normally afterwards
  endtask
endclass
