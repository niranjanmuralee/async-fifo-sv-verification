//-----------------------------------------------------
// FIFO Interface: clocking blocks, modports,
// functional coverage and SVA
//-----------------------------------------------------
interface intf #(
  parameter int DATA_WIDTH = 8
)(
  input logic wr_clk,
  input logic rd_clk
);

  logic                  wr_rst_n;
  logic                  rd_rst_n;
  logic                  wr_en;
  logic [DATA_WIDTH-1:0] wr_data;
  logic                  full;
  logic                  rd_en;
  logic [DATA_WIDTH-1:0] rd_data;
  logic                  empty;

  // Clock half-periods in ns. The testbench top reads these, so a test
  // can change the clock ratio at run time.
  int wr_half = 5;
  int rd_half = 8;

  // Counters filled by assertions / cover properties
  int sva_fails          = 0;
  int cov_full_hits      = 0;
  int cov_empty_hits     = 0;
  int cov_wr_b2b_hits    = 0;
  int cov_rd_b2b_hits    = 0;
  int cov_overflow_hits  = 0;
  int cov_underflow_hits = 0;

  //---------------------------------------------------
  // Clocking blocks: all TB signal access goes through these
  //---------------------------------------------------
  clocking wr_cb @(posedge wr_clk);
    default input #1step output #1;
    output wr_en, wr_data;
    input  full;
  endclocking

  clocking rd_cb @(posedge rd_clk);
    default input #1step output #1;
    output rd_en;
    input  empty;
  endclocking

  clocking wr_mon_cb @(posedge wr_clk);
    default input #1step;
    input wr_rst_n, wr_en, wr_data, full;
  endclocking

  clocking rd_mon_cb @(posedge rd_clk);
    default input #1step;
    input rd_rst_n, rd_en, rd_data, empty;
  endclocking

  modport DRV (clocking wr_cb, clocking rd_cb, output wr_rst_n, rd_rst_n);
  modport MON (clocking wr_mon_cb, clocking rd_mon_cb);

  //---------------------------------------------------
  // Functional coverage (handshake / flag behaviour)
  // Data, occupancy, wrap-around, clock ratio are covered
  // in coverage.sv from the scoreboard's reference model.
  //---------------------------------------------------
  covergroup cg_wr @(posedge wr_clk);
    option.per_instance = 1;
    cp_wr_en : coverpoint wr_en iff (wr_rst_n) {
      bins idle  = {0};
      bins write = {1};
    }
    cp_full : coverpoint full iff (wr_rst_n) {
      bins not_full = {0};
      bins is_full  = {1};
    }
    // 4 bins, including write-while-full (overflow attempt)
    cx_wr_full : cross cp_wr_en, cp_full;

    cp_wr_burst : coverpoint wr_en iff (wr_rst_n) {
      bins start  = (0 => 1);
      bins b2b    = (1 => 1);
      bins gap    = (1 => 0 => 1);
      bins burst8 = (1 [* 8]);
    }
    cp_full_edge : coverpoint full iff (wr_rst_n) {
      bins filled   = (0 => 1);
      bins unfilled = (1 => 0);
    }
  endgroup

  covergroup cg_rd @(posedge rd_clk);
    option.per_instance = 1;
    cp_rd_en : coverpoint rd_en iff (rd_rst_n) {
      bins idle = {0};
      bins read = {1};
    }
    cp_empty : coverpoint empty iff (rd_rst_n) {
      bins not_empty = {0};
      bins is_empty  = {1};
    }
    // 4 bins, including read-while-empty (underflow attempt)
    cx_rd_empty : cross cp_rd_en, cp_empty;

    cp_rd_burst : coverpoint rd_en iff (rd_rst_n) {
      bins start  = (0 => 1);
      bins b2b    = (1 => 1);
      bins gap    = (1 => 0 => 1);
      bins burst8 = (1 [* 8]);
    }
    cp_empty_edge : coverpoint empty iff (rd_rst_n) {
      bins emptied  = (0 => 1);
      bins refilled = (1 => 0);
    }
  endgroup

  cg_wr cov_wr = new();
  cg_rd cov_rd = new();

  //---------------------------------------------------
  // SystemVerilog Assertions
  //---------------------------------------------------
  // 1. full must be 0 during write reset
  property p_reset_full;
    @(posedge wr_clk) !wr_rst_n |-> (full == 1'b0);
  endproperty
  a_reset_full: assert property (p_reset_full)
    else begin sva_fails++; $error("[%0t] [ SVA ] FAIL: full not 0 during wr_rst_n", $time); end

  // 2. empty must be 1 during read reset
  property p_reset_empty;
    @(posedge rd_clk) !rd_rst_n |-> (empty == 1'b1);
  endproperty
  a_reset_empty: assert property (p_reset_empty)
    else begin sva_fails++; $error("[%0t] [ SVA ] FAIL: empty not 1 during rd_rst_n", $time); end

  // 3. Flags are never X/Z once out of reset
  property p_full_known;
    @(posedge wr_clk) disable iff (!wr_rst_n) !$isunknown(full);
  endproperty
  a_full_known: assert property (p_full_known)
    else begin sva_fails++; $error("[%0t] [ SVA ] FAIL: full is X/Z", $time); end

  property p_empty_known;
    @(posedge rd_clk) disable iff (!rd_rst_n) !$isunknown(empty);
  endproperty
  a_empty_known: assert property (p_empty_known)
    else begin sva_fails++; $error("[%0t] [ SVA ] FAIL: empty is X/Z", $time); end

  // 4. rd_data is known after an accepted read
  property p_valid_rd_data;
    @(posedge rd_clk) disable iff (!rd_rst_n)
    (rd_en && !empty) |=> !$isunknown(rd_data);
  endproperty
  a_valid_rd_data: assert property (p_valid_rd_data)
    else begin sva_fails++; $error("[%0t] [ SVA ] FAIL: rd_data X/Z after valid read", $time); end

  // 5. rd_data holds its value unless a read was accepted (this also proves
  //    an underflow attempt does not disturb the output)
  property p_rd_data_stable;
    @(posedge rd_clk) disable iff (!rd_rst_n)
    !(rd_en && !empty) |=> $stable(rd_data);
  endproperty
  a_rd_data_stable: assert property (p_rd_data_stable)
    else begin sva_fails++; $error("[%0t] [ SVA ] FAIL: rd_data changed without an accepted read", $time); end

  //---------------------------------------------------
  // Cover properties: prove the scenarios really happened
  //---------------------------------------------------
  c_full_reached  : cover property (@(posedge wr_clk) disable iff (!wr_rst_n) $rose(full))  cov_full_hits++;
  c_empty_reached : cover property (@(posedge rd_clk) disable iff (!rd_rst_n) $rose(empty)) cov_empty_hits++;
  c_wr_b2b        : cover property (@(posedge wr_clk) disable iff (!wr_rst_n) (wr_en && !full)[*4]) cov_wr_b2b_hits++;
  c_rd_b2b        : cover property (@(posedge rd_clk) disable iff (!rd_rst_n) (rd_en && !empty)[*4]) cov_rd_b2b_hits++;
  c_overflow      : cover property (@(posedge wr_clk) disable iff (!wr_rst_n) (wr_en && full))  cov_overflow_hits++;
  c_underflow     : cover property (@(posedge rd_clk) disable iff (!rd_rst_n) (rd_en && empty)) cov_underflow_hits++;

  function void report_cov();
    $display("[ COVERAGE ] Interface write-side handshake = %0.2f %%", cov_wr.get_inst_coverage());
    $display("[ COVERAGE ] Interface read-side  handshake = %0.2f %%", cov_rd.get_inst_coverage());
    $display("[ SVA COVER ] full reached=%0d | empty reached=%0d | 4+ b2b writes=%0d | 4+ b2b reads=%0d | overflow attempts=%0d | underflow attempts=%0d",
             cov_full_hits, cov_empty_hits, cov_wr_b2b_hits, cov_rd_b2b_hits,
             cov_overflow_hits, cov_underflow_hits);
  endfunction

endinterface
