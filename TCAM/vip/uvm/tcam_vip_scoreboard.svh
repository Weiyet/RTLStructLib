class tcam_vip_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(tcam_vip_scoreboard)
    virtual tcam_vip_if vif;
    bit [DEPTH-1:0] valid;
    key_t keys[DEPTH], masks[DEPTH];
    data_t payloads[DEPTH];
    int checked;
    bit reset_seen;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        pins_t pins;
        bit [DEPTH-1:0] hits;
        addr_t first;
        data_t value;
        bit error, lookup;
        int count;
        forever begin
            @(posedge vif.clk);
            pins = vif.pins;
            if (pins.reset) begin
                valid = 0;
                reset_seen = 1;
            end
            if (!reset_seen) continue;
            hits = 0;
            first = 0;
            value = 0;
            count = 0;
            lookup = !pins.reset && pins.search_en;
            if (lookup) begin
                checked++;
                for (int slot = 0; slot < DEPTH; slot++) begin
                    if (valid[slot] && (keys[slot] | masks[slot]) == (pins.query | masks[slot])) begin
                        if (count == 0) begin
                            first = addr_t'(slot);
                            value = payloads[slot];
                        end
                        hits[slot] = 1;
                        count++;
                    end
                end
            end
            error = 0;
            if (!pins.reset && (pins.write_en || pins.invalidate)) begin
                error = int'(pins.addr) >= DEPTH;
                if (!error) begin
                    valid[pins.addr] = !pins.invalidate;
                    keys[pins.addr] = pins.key;
                    masks[pins.addr] = pins.mask;
                    payloads[pins.addr] = pins.data;
                end
            end
            #1ns;
            if (vif.result_valid !== lookup || vif.update_error !== error ||
                vif.match !== (count != 0) || vif.multi_match !== (count > 1) ||
                vif.match_vec !== hits || vif.match_addr !== first || vif.match_data !== value)
                `uvm_fatal("TCAM", $sformatf("query=%h expected hits/address/data=%h/%d/%h got %h/%d/%h",
                    pins.query, hits, first, value, vif.match_vec, vif.match_addr, vif.match_data))
        end
    endtask

    function void check_phase(uvm_phase phase);
        if (checked == 0) `uvm_fatal("EMPTY", "No searches checked")
        `uvm_info("RESULT", $sformatf("VIP PASSED: %0d transactions", checked), UVM_LOW)
    endfunction
endclass
