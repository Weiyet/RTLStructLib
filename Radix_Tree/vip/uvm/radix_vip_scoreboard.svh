class radix_vip_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(radix_vip_scoreboard)
    virtual radix_vip_if vif;
    typedef struct packed {
        key_t base;
        len_t len;
    } prefix_t;
    value_t entries[prefix_t];
    len_t len;
    key_t key;
    value_t value;
    bit error, pending, stalled, reset_seen;
    int checked, age;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void predict(pins_t p);
        prefix_t target;
        key_t mask;
        int width;
        error = 1;
        key = 0;
        len = 0;
        value = 0;
        width = $bits(key_t);
        if (p.op != 3 && int'(p.len) > width) return;
        // Search from most specific to least specific in the reference map.
        for (int n = p.op == 3 ? width : int'(p.len); n >= 0; n--) begin
            mask = '1;
            mask = mask << (width - n);
            target = '{base:p.key & mask, len:len_t'(n)};
            if (p.op == 0 && (entries.exists(target) != 0 || entries.num() < DEPTH))
                entries[target] = p.value;
            if (entries.exists(target) != 0) begin
                error = 0;
                key = target.base;
                len = target.len;
                value = entries[target];
                if (p.op == 1) entries.delete(target);
                return;
            end
            if (p.op != 3) return;
        end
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
                        vif.rsp_len !== len || vif.rsp_value !== value || int'(vif.count) !== entries.num() ||
                        vif.empty !== (entries.num() == 0) || vif.full !== (entries.num() == DEPTH))
                        `uvm_fatal("RADIX", $sformatf("expected %b/%h/%d/%h got %b/%h/%d/%h",
                                   error, key, len, value, vif.rsp_error, vif.rsp_key, vif.rsp_len, vif.rsp_value))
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
