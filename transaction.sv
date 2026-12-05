//-----------------------------------------------------
// Transaction + extended transactions (inheritance)
//-----------------------------------------------------
class transaction;

  rand op_e         op;
  rand kind_e       kind;
  rand data_t       data;
  rand int unsigned gap;      // idle cycles before this operation
  randc bit [3:0]   id;       // cycles through all 16 values before repeating

  constraint c_kind {
    kind dist {K_LOW := 2, K_MID := 6, K_HIGH := 2, K_CORNER := 1};
  }

  constraint c_data {
    (kind == K_LOW)    -> data inside {[0:84]};
    (kind == K_MID)    -> data inside {[85:169]};
    (kind == K_HIGH)   -> data inside {[170:254]};
    (kind == K_CORNER) -> data inside {8'h00, 8'hFF, 8'h55, 8'hAA};
  }

  constraint c_gap {
    gap dist {0 := 50, [1:3] :/ 40, [4:10] :/ 10};
  }

  // Virtual so a derived blueprint is copied as the derived type
  virtual function transaction copy();
    transaction c = new();
    copy_to(c);
    return c;
  endfunction

  function void copy_to(transaction c);
    c.op   = this.op;
    c.kind = this.kind;
    c.data = this.data;
    c.gap  = this.gap;
    c.id   = this.id;
  endfunction

  virtual function void display(string tag = "[ TRANS ]");
    $display("[%0t] %s op=%s kind=%s data=0x%0h gap=%0d id=%0d",
             $time, tag, op.name(), kind.name(), data, gap, id);
  endfunction

endclass

// Back-to-back traffic: the base gap constraint is switched off
class burst_trans extends transaction;
  constraint c_burst { gap == 0; }

  function new();
    super.new();
    c_gap.constraint_mode(0);
  endfunction

  virtual function transaction copy();
    burst_trans c = new();
    copy_to(c);
    return c;
  endfunction
endclass

// Sparse traffic: overrides the base constraint by using the same name
class slow_trans extends transaction;
  constraint c_gap { gap inside {[5:12]}; }

  virtual function transaction copy();
    slow_trans c = new();
    copy_to(c);
    return c;
  endfunction
endclass

// Corner data values only (overrides c_kind)
class corner_trans extends transaction;
  constraint c_kind { kind == K_CORNER; }

  virtual function transaction copy();
    corner_trans c = new();
    copy_to(c);
    return c;
  endfunction
endclass
