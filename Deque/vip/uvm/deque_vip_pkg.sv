package deque_vip_pkg;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    typedef bit [`DEQUE_WIDTH-1:0] word_t;

    class deque_vip_item extends uvm_sequence_item;
        `uvm_object_utils(deque_vip_item)
        bit rst_n, valid, push, back;
        word_t data_in;
        function new(string name = "item");
            super.new(name);
        endfunction
    endclass

    class deque_vip_sequence extends uvm_sequence #(deque_vip_item);
        `uvm_object_utils(deque_vip_sequence)
        function new(string name = "seq");
            super.new(name);
        endfunction

        task send(bit push, bit back, bit valid = 1, bit rst_n = 1);
            deque_vip_item item = new();
            start_item(item);
            item.rst_n = rst_n;
            item.valid = valid;
            item.push = push;
            item.back = back;
            for (int offset = 0; offset < `DEQUE_WIDTH; offset += 32)
                item.data_in |= word_t'($urandom) << offset;
            finish_item(item);
        endtask

        task body();
            for (int side = 0; side < 2; side++) begin
                send(0, side[0]);
                repeat (`DEQUE_DEPTH + 1) send(1, side[0]);
                send(0, side[0], 0);
                repeat (`DEQUE_DEPTH + 1) begin
                    send(0, !side[0]);
                    send(1, side[0]);
                end
                send(0, side[0], 1, 0);
            end
            repeat (1000) send(bit'($urandom), bit'($urandom), $urandom_range(4) != 0);
            repeat (`DEQUE_DEPTH + 1) send(0, 0);
        endtask
    endclass

    class deque_vip_driver extends uvm_driver #(deque_vip_item);
        `uvm_component_utils(deque_vip_driver)
        virtual deque_vip_if vif;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        task run_phase(uvm_phase phase);
            forever begin
                seq_item_port.get_next_item(req);
                @(negedge vif.clk);
                vif.rst_n = req.rst_n;
                vif.valid = req.valid;
                vif.push = req.push;
                vif.back = req.back;
                vif.data_in = req.data_in;
                @(posedge vif.clk);
                #1ns;
                vif.valid = 0;
                seq_item_port.item_done();
            end
        endtask
    endclass

    class deque_vip_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(deque_vip_scoreboard)
        virtual deque_vip_if vif;
        word_t model[$];
        int unsigned checked;
        bit initialized;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            bit ready;
            word_t expected;
            forever begin
                @(posedge vif.clk);
                ready = vif.rst_n && (vif.push ? model.size() < `DEQUE_DEPTH : model.size() > 0);
                expected = '0;
                if (model.size() > 0)
                    expected = vif.back ? model[$] : model[0];
                if (initialized && (vif.ready !== ready || vif.data_out !== expected ||
                    vif.empty !== (model.size() == 0) || vif.full !== (model.size() == `DEQUE_DEPTH)))
                    `uvm_fatal("DEQUE", $sformatf("size=%0d expected=%h actual=%h ready=%b expected_ready=%b",
                        model.size(), expected, vif.data_out, vif.ready, ready))
                if (!vif.rst_n) begin
                    initialized = 1;
                    model.delete();
                end else if (initialized && vif.valid && ready) begin
                    checked++;
                    if (vif.push && vif.back) model.push_back(vif.data_in);
                    else if (vif.push) model.push_front(vif.data_in);
                    else if (vif.back) void'(model.pop_back());
                    else void'(model.pop_front());
                end
            end
        endtask

        function void check_phase(uvm_phase phase);
            if (checked == 0 || model.size() != 0)
                `uvm_fatal("DEQUE", "Expected accepted traffic and a final drain")
            `uvm_info("DEQUE", $sformatf("VIP PASSED: %0d transactions", checked), UVM_LOW)
        endfunction
    endclass

    class deque_vip_agent extends uvm_agent;
        `uvm_component_utils(deque_vip_agent)
        uvm_sequencer #(deque_vip_item) sequencer;
        deque_vip_driver driver;
        deque_vip_scoreboard scoreboard;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            virtual deque_vip_if vif;
            super.build_phase(phase);
            if (!uvm_config_db#(virtual deque_vip_if)::get(this, "", "vif", vif))
                `uvm_fatal("CONFIG", "Missing deque interface")
            scoreboard = deque_vip_scoreboard::type_id::create("scoreboard", this);
            scoreboard.vif = vif;
            if (get_is_active() == UVM_ACTIVE) begin
                driver = deque_vip_driver::type_id::create("driver", this);
                driver.vif = vif;
                sequencer = new("sequencer", this);
            end
        endfunction
        function void connect_phase(uvm_phase phase);
            if (driver != null)
                driver.seq_item_port.connect(sequencer.seq_item_export);
        endfunction
    endclass

    class deque_vip_test extends uvm_test;
        `uvm_component_utils(deque_vip_test)
        deque_vip_agent agent;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            agent = deque_vip_agent::type_id::create("agent", this);
        endfunction
        task run_phase(uvm_phase phase);
            deque_vip_sequence seq = new();
            phase.raise_objection(this);
            seq.start(agent.sequencer);
            phase.drop_objection(this);
        endtask
    endclass
endpackage
