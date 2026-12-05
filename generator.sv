//-----------------------------------------------------
// Generator: randomises a blueprint, copies it (polymorphic copy)
// and sends writes and reads to separate driver mailboxes.
//-----------------------------------------------------
class generator;

  transaction blueprint;
  mailbox     gen2wr;
  mailbox     gen2rd;
  int         total;

  function new(mailbox gen2wr, mailbox gen2rd);
    this.gen2wr    = gen2wr;
    this.gen2rd    = gen2rd;
    this.blueprint = new();
    this.total     = 0;
  endfunction

  task run(int nw, int nr);
    burst_trans bt;
    if ($cast(bt, blueprint))   // dynamic cast: which blueprint is active?
      $display("[%0t] [ GENERATOR ] burst blueprint: nw=%0d nr=%0d", $time, nw, nr);
    else
      $display("[%0t] [ GENERATOR ] non-burst blueprint: nw=%0d nr=%0d", $time, nw, nr);
    push(OP_WRITE, nw, gen2wr);
    push(OP_READ,  nr, gen2rd);
  endtask

  task push(op_e want, int n, mailbox mb);
    transaction t;
    repeat (n) begin
      if (!blueprint.randomize() with { op == want; })
        $fatal(1, "[ GENERATOR ] Randomization failed");
      t = blueprint.copy();
      mb.put(t);
      total++;
    end
  endtask

endclass
