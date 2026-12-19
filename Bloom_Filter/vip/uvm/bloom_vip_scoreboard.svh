class bloom_vip_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(bloom_vip_scoreboard)
    virtual bloom_vip_if vif;
    bit seen_a[1 << INDEX_WIDTH], seen_b[1 << INDEX_WIDTH];
    int checked;
    bit reset_seen;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    // Divide the entire padded key by the polynomial over GF(2).
    function automatic bit [31:0] remainder(key_t key);
        bit [KEY_WIDTH+31:0] dividend;
        dividend = {key, 32'b0};
        for (int i = KEY_WIDTH-1; i >= 0; i--)
            if (dividend[i+32]) dividend[i +: 33] ^= 33'h104c11db7;
        return dividend[31:0];
    endfunction

    task run_phase(uvm_phase phase);
        pins_t p;
        bit expected, valid;
        bit [31:0] hash;
        forever begin
            @(posedge vif.clk);
            p = vif.pins;
            if (p.reset || p.clear) begin
                reset_seen = 1;
                foreach (seen_a[i]) begin
                    seen_a[i] = 0;
                    seen_b[i] = 0;
                end
            end
            if (!reset_seen) continue;
            valid = p.query_en && !p.reset && !p.clear;
            hash = remainder(p.query);
            expected = valid && seen_a[hash[0 +: INDEX_WIDTH]] && seen_b[hash[16 +: INDEX_WIDTH]];
            if (p.insert_en && !p.reset && !p.clear) begin
                hash = remainder(p.key);
                seen_a[hash[0 +: INDEX_WIDTH]] = 1;
                seen_b[hash[16 +: INDEX_WIDTH]] = 1;
            end
            #1ns;
            if (vif.result_valid !== valid || vif.possibly_present !== expected)
                `uvm_fatal("BLOOM", $sformatf("query=%h expected=%b/%b got=%b/%b",
                           p.query, valid, expected, vif.result_valid, vif.possibly_present))
            if (valid) checked++;
        end
    endtask

    function void check_phase(uvm_phase phase);
        if (checked == 0) `uvm_fatal("EMPTY", "No queries checked")
        `uvm_info("RESULT", $sformatf("VIP PASSED: %0d transactions", checked), UVM_LOW)
    endfunction
endclass
