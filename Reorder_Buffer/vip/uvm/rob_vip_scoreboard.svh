class rob_vip_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(rob_vip_scoreboard)
    virtual rob_vip_if vif;
    typedef struct packed {
        tag_t ticket;
        bit done;
        data_t data;
    } entry_t;
    entry_t pending[$];
    tag_t next_tag;
    int checked;
    bit reset_seen;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        pins_t p;
        entry_t first, item;
        bit active, valid, pop, ready, error;
        forever begin
            @(posedge vif.clk);
            p = vif.pins;
            if (!reset_seen && !p.reset) continue;
            first = '0;
            if (pending.size() != 0) first = pending[0];
            active = !p.reset && !p.flush;
            valid = active && first.done;
            pop = valid && p.ready;
            ready = active && (pending.size() < DEPTH || pop);
            error = active && p.finish_valid;
            if (error) begin
                foreach (pending[i]) begin
                    if (pending[i].ticket == p.ticket && !pending[i].done) begin
                        pending[i].done = 1;
                        pending[i].data = p.data;
                        error = 0;
                    end
                end
            end
            if ((!p.reset && int'(vif.count) !== pending.size()) ||
                vif.alloc_ready !== ready || vif.alloc_tag !== (ready ? next_tag : '0) ||
                vif.complete_error !== error || vif.retire_valid !== valid ||
                vif.retire_tag !== (valid ? first.ticket : '0) ||
                vif.retire_data !== (valid ? first.data : '0))
                `uvm_fatal("ROB", $sformatf("pins=%h count=%d next=%h head=%h", p, pending.size(), next_tag, first))
            if (!active) begin
                pending.delete();
                if (p.reset) begin
                    reset_seen = 1;
                    next_tag = '0;
                end
            end else begin
                if (pop) begin
                    void'(pending.pop_front());
                    checked++;
                end
                if (p.allocate && ready) begin
                    item = '{ticket:next_tag, default:0};
                    pending.push_back(item);
                    if (int'(next_tag[INDEX_WIDTH-1:0]) == DEPTH-1)
                        next_tag = ((next_tag >> INDEX_WIDTH) + 1'b1) << INDEX_WIDTH;
                    else next_tag++;
                end
            end
        end
    endtask

    function void check_phase(uvm_phase phase);
        if (checked == 0) `uvm_fatal("EMPTY", "No entries retired")
        `uvm_info("RESULT", $sformatf("VIP PASSED: %0d transactions", checked), UVM_LOW)
    endfunction
endclass
