class cll_vip_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(cll_vip_scoreboard)
    virtual cll_vip_if vif;
    addr_t addresses[$];
    data_t values[$];
    cll_vip_item pending;
    int unsigned checked, age;
    bit reset_seen;
    data_t result;
    addr_t previous, following;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function int find_addr(addr_t addr);
        foreach (addresses[index])
            if (addresses[index] == addr) return index;
        return -1;
    endfunction

    function addr_t first_free();
        for (int addr = 0; addr < CAPACITY; addr++)
            if (find_addr(addr_t'(addr)) < 0) return addr_t'(addr);
        return NIL;
    endfunction

    function void complete_request(cll_vip_item item);
        int count = addresses.size();
        int pos = find_addr(item.addr);
        bit fault = 0;
        addr_t free_addr;
        case (item.op)
            READ_ADDR: begin
                fault = pos < 0;
                if (!fault) begin
                    result = values[pos];
                    previous = addresses[(pos + count - 1) % count];
                    following = addresses[(pos + 1) % count];
                end
            end
            INSERT_ADDR, INSERT_INDEX: begin
                if (item.op == INSERT_INDEX) pos = int'(item.addr);
                else if (item.addr >= NIL) pos = count;
                fault = count == CAPACITY || pos < 0;
                if (!fault) begin
                    free_addr = first_free();
                    if (pos >= count) begin
                        addresses.push_back(free_addr);
                        values.push_back(item.data);
                    end else begin
                        addresses.insert(pos, free_addr);
                        values.insert(pos, item.data);
                    end
                end
            end
            DELETE_VALUE, DELETE_ADDR, DELETE_INDEX: begin
                if (item.op == DELETE_INDEX) pos = int'(item.addr);
                if (item.op == DELETE_VALUE) begin
                    pos = -1;
                    foreach (values[index]) begin
                        if (values[index] == item.data) begin
                            pos = index;
                            break;
                        end
                    end
                end
                fault = pos < 0 || pos >= count;
                if (!fault) begin
                    addresses.delete(pos);
                    values.delete(pos);
                end
            end
            default: fault = 1;
        endcase
        if (vif.fault !== fault)
            `uvm_fatal("FAULT", $sformatf("op=%0d addr=%0d expected fault=%b", item.op, item.addr, fault))
        checked++;
    endfunction

    function void check_outputs();
        int count = addresses.size();
        addr_t head = count == 0 ? NIL : addresses[0];
        addr_t tail = count == 0 ? NIL : addresses[$];
        if (vif.length !== addr_t'(count) || vif.head !== head || vif.tail !== tail ||
            vif.empty !== (count == 0) || vif.full !== (count == CAPACITY))
            `uvm_fatal("STATE", $sformatf("Expected length/head/tail=%0d/%0d/%0d, got %0d/%0d/%0d",
                count, head, tail, vif.length, vif.head, vif.tail))
        if (vif.data_out !== result || vif.pre_node_addr !== previous || vif.next_node_addr !== following)
            `uvm_fatal("LINKS", $sformatf("Expected data/prev/next=%h/%0d/%0d, got %h/%0d/%0d",
                result, previous, following, vif.data_out, vif.pre_node_addr, vif.next_node_addr))
    endfunction

    task run_phase(uvm_phase phase);
        bit accepted;
        forever begin
            @(posedge vif.clk);
            accepted = !vif.rst && vif.op_start && !vif.busy && !vif.op_done;
            if (vif.rst || accepted) begin
                result = 0;
                previous = NIL;
                following = NIL;
                age = 0;
            end
            if (vif.rst) begin
                reset_seen = 1;
                pending = null;
                addresses.delete();
                values.delete();
            end else if (accepted) begin
                pending = new();
                pending.op = vif.op;
                pending.addr = vif.addr_in;
                pending.data = vif.data_in;
            end
            #1ns;
            if (!reset_seen) continue;
            if (vif.op_done) begin
                if (pending == null || accepted)
                    `uvm_fatal("PROTOCOL", "Unexpected completion")
                complete_request(pending);
                pending = null;
            end else if (vif.fault)
                `uvm_fatal("PROTOCOL", "Fault outside completion")
            if (vif.busy !== (pending != null))
                `uvm_fatal("PROTOCOL", "Busy disagrees with outstanding request")
            if (pending != null) begin
                age++;
                if (age > CAPACITY + 2)
                    `uvm_fatal("TIMEOUT", "Operation exceeded one ring traversal")
            end
            check_outputs();
        end
    endtask

    function void check_phase(uvm_phase phase);
        if (checked == 0 || pending != null)
            `uvm_fatal("INCOMPLETE", "Expected completed traffic and no outstanding request")
        `uvm_info("RESULT", $sformatf("VIP PASSED: %0d transactions", checked), UVM_LOW)
    endfunction
endclass
