class bst_vip_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(bst_vip_scoreboard)
    virtual bst_vip_if vif;
    value_t entries[key_t];
    key_t key;
    value_t value;
    bit error, pending, stalled, reset_seen;
    int checked, age;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void predict(pins_t p);
        error = 1;
        key = 0;
        value = 0;
        if (p.op == 0 && (entries.exists(p.key) != 0 || entries.num() < DEPTH))
            entries[p.key] = p.value;
        foreach (entries[k]) begin
            if (k == p.key || (p.op == 3 && k > p.key && (error || k < key))) begin
                key = k;
                value = entries[k];
                error = 0;
            end
        end
        if (p.op == 1 && !error) entries.delete(key);
    endfunction

    task run_phase(uvm_phase phase);
        forever begin
            @(posedge vif.clk);
            if (vif.pins.reset) begin
                entries.delete();
                reset_seen = 1;
                pending = 0;
                stalled = 0;
            end else if (reset_seen) begin
                if (vif.req_ready !== !pending || (stalled && !vif.rsp_valid))
                    `uvm_fatal("PROTOCOL", "Unexpected ready or dropped response")
                if (vif.rsp_valid) begin
                    if (!pending || vif.rsp_error !== error || vif.rsp_key !== key ||
                        vif.rsp_value !== value || int'(vif.count) !== entries.num() ||
                        vif.empty !== (entries.num() == 0) || vif.full !== (entries.num() == DEPTH))
                        `uvm_fatal("BST", $sformatf("expected %b/%h/%h got %b/%h/%h",
                                   error, key, value, vif.rsp_error, vif.rsp_key, vif.rsp_value))
                    stalled = !vif.pins.ready;
                    if (!stalled) begin
                        pending = 0;
                        checked++;
                    end
                end else if (pending) begin
                    age++;
                    if (age > vif.max_cycles) `uvm_fatal("TIMEOUT", "Tree command exceeded cycle limit")
                end else if (vif.pins.valid) begin
                    predict(vif.pins);
                    pending = 1;
                    age = 0;
                end
            end
        end
    endtask

    function void check_phase(uvm_phase phase);
        if (pending || checked == 0) `uvm_fatal("EMPTY", "Missing response")
        `uvm_info("RESULT", $sformatf("VIP PASSED: %0d transactions", checked), UVM_LOW)
    endfunction
endclass
