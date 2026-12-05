//-----------------------------------------------------
// Functional coverage fed by the scoreboard's model
//-----------------------------------------------------
class fifo_cov;

  // Data values seen on accepted writes and reads
  covergroup cg_data with function sample(op_e op, data_t d);
    option.per_instance = 1;
    cp_op : coverpoint op { bins wr = {OP_WRITE}; bins rd = {OP_READ}; }
    cp_d  : coverpoint d {
      bins zero = {0};
      bins low  = {[1:84]};
      bins mid  = {[85:169]};
      bins high = {[170:254]};
      bins max  = {255};
    }
    cx_op_d : cross cp_op, cp_d;
  endgroup

  // Occupancy AFTER each accepted operation.
  // Only the two physically impossible combinations are ignored:
  // a write cannot leave the FIFO empty, a read cannot leave it full.
  covergroup cg_occ with function sample(op_e op, int occ);
    option.per_instance = 1;
    cp_op  : coverpoint op { bins wr = {OP_WRITE}; bins rd = {OP_READ}; }
    cp_occ : coverpoint occ {
      bins empty       = {0};
      bins one         = {1};
      bins low         = {[2:DEPTH/2-1]};
      bins half        = {DEPTH/2};
      bins high        = {[DEPTH/2+1:DEPTH-2]};
      bins almost_full = {DEPTH-1};
      bins full        = {DEPTH};
    }
    cx_op_occ : cross cp_op, cp_occ {
      ignore_bins wr_to_empty = binsof(cp_op.wr) && binsof(cp_occ.empty);
      ignore_bins rd_to_full  = binsof(cp_op.rd) && binsof(cp_occ.full);
    }
  endgroup

  // Pointer wrap-around: accepted operations since the last reset
  covergroup cg_wrap with function sample(op_e op, int total);
    option.per_instance = 1;
    cp_op   : coverpoint op { bins wr = {OP_WRITE}; bins rd = {OP_READ}; }
    cp_laps : coverpoint total {
      bins lap1  = {[1:DEPTH]};
      bins lap2  = {[DEPTH+1:2*DEPTH]};
      bins lap3p = {[2*DEPTH+1:$]};
    }
    cx_wrap : cross cp_op, cp_laps;
  endgroup

  // Read and write happening close together in time
  covergroup cg_conc with function sample(bit overlap);
    option.per_instance = 1;
    cp_overlap : coverpoint overlap {
      bins solo       = {0};
      bins overlapped = {1};
    }
  endgroup

  // Clock ratio under test
  covergroup cg_ratio with function sample(int wh, int rh);
    option.per_instance = 1;
    cp_ratio : coverpoint (wh < rh ? 0 : (wh == rh ? 1 : 2)) {
      bins wr_faster = {0};
      bins equal     = {1};
      bins rd_faster = {2};
    }
  endgroup

  function new();
    cg_data  = new();
    cg_occ   = new();
    cg_wrap  = new();
    cg_conc  = new();
    cg_ratio = new();
  endfunction

  function void sample_wr(data_t d, int occ, int total, bit overlap);
    cg_data.sample(OP_WRITE, d);
    cg_occ.sample(OP_WRITE, occ);
    cg_wrap.sample(OP_WRITE, total);
    cg_conc.sample(overlap);
  endfunction

  function void sample_rd(data_t d, int occ, int total, bit overlap);
    cg_data.sample(OP_READ, d);
    cg_occ.sample(OP_READ, occ);
    cg_wrap.sample(OP_READ, total);
    cg_conc.sample(overlap);
  endfunction

  function void sample_ratio(int wh, int rh);
    cg_ratio.sample(wh, rh);
  endfunction

  function void report();
    $display("[ COVERAGE ] data values         = %0.2f %%", cg_data.get_inst_coverage());
    $display("[ COVERAGE ] occupancy x op      = %0.2f %%", cg_occ.get_inst_coverage());
    $display("[ COVERAGE ] pointer wrap-around = %0.2f %%", cg_wrap.get_inst_coverage());
    $display("[ COVERAGE ] concurrent activity = %0.2f %%", cg_conc.get_inst_coverage());
    $display("[ COVERAGE ] clock ratio         = %0.2f %%", cg_ratio.get_inst_coverage());
  endfunction

endclass
