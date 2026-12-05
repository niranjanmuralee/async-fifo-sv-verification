//-----------------------------------------------------
// Test program
//  Run Options (EDA Playground):
//    +TEST=<name>   run one test, e.g. +TEST=fill_overflow
//    +VERBOSE       print every PASS line
//-----------------------------------------------------
program test(intf fifo_if);
  import fifo_pkg::*;

  environment env;
  base_test   tests[$];
  string      sel;

  test_concurrent_random t_conc;
  test_fill_overflow     t_fill;
  test_drain_underflow   t_drain;
  test_burst_wrap        t_burst;
  test_wr_fast_rd_slow   t_wfast;
  test_rd_fast_wr_slow   t_rfast;
  test_equal_clocks      t_equal;
  test_corner_data       t_corner;
  test_mid_reset         t_reset;

  initial begin
    env = new(fifo_if);
    env.start();

    if ($test$plusargs("VERBOSE")) env.scb.verbose = 1'b1;
    if (!$value$plusargs("TEST=%s", sel)) sel = "";

    t_conc   = new(env);  tests.push_back(t_conc);
    t_fill   = new(env);  tests.push_back(t_fill);
    t_drain  = new(env);  tests.push_back(t_drain);
    t_burst  = new(env);  tests.push_back(t_burst);
    t_wfast  = new(env);  tests.push_back(t_wfast);
    t_rfast  = new(env);  tests.push_back(t_rfast);
    t_equal  = new(env);  tests.push_back(t_equal);
    t_corner = new(env);  tests.push_back(t_corner);
    t_reset  = new(env);  tests.push_back(t_reset);

    foreach (tests[i])
      if (sel == "" || sel == tests[i].name)
        tests[i].run();             // polymorphic call

    env.final_report();
    $finish;
  end

endprogram
