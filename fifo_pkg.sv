//-----------------------------------------------------
// Package: shared types + all verification classes
// Keep ADDR_SIZE equal to the DUT parameter in testbench.sv
//-----------------------------------------------------
package fifo_pkg;

  parameter int DATA_WIDTH  = 8;
  parameter int ADDR_SIZE   = 4;
  parameter int DEPTH       = 1 << ADDR_SIZE;
  parameter int DEF_WR_HALF = 5;    // 100   MHz
  parameter int DEF_RD_HALF = 8;    //  62.5 MHz

  typedef bit [DATA_WIDTH-1:0] data_t;
  typedef enum {OP_WRITE, OP_READ}                  op_e;
  typedef enum {K_LOW, K_MID, K_HIGH, K_CORNER}     kind_e;

  `include "transaction.sv"
  `include "generator.sv"
  `include "driver.sv"
  `include "monitor.sv"
  `include "coverage.sv"
  `include "scoreboard.sv"
  `include "environment.sv"
  `include "tests.sv"

endpackage
