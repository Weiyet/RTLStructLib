package bst_vip_pkg;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import bst_vip_params::*;
    `include "uvm_macros.svh"

    task automatic drive(virtual bst_vip_if bus, input pins_t request);
        @(negedge bus.clk);
        bus.pins = request;
        @(posedge bus.clk);
        if (request.valid && !bus.req_ready)
            `uvm_fatal("BUSY", "Unexpected blocked request")
        if (request.valid) begin
            @(negedge bus.clk);
            bus.pins = '0;
            while (!bus.rsp_valid) @(negedge bus.clk);
            repeat ($urandom_range(3)) @(negedge bus.clk);
            bus.pins.ready = 1;
            @(posedge bus.clk);
        end
        #2ns;
    endtask

    class bst_vip_item extends uvm_sequence_item;
        `uvm_object_utils(bst_vip_item)
        pins_t pins;
        function new(string name = "item");
            super.new(name);
        endfunction
    endclass

    class bst_vip_sequence extends uvm_sequence #(bst_vip_item);
        `uvm_object_utils(bst_vip_sequence)
        virtual bst_vip_if external_bus;
        function new(string name = "seq");
            super.new(name);
        endfunction

        task send(pins_t pins = '0);
            bst_vip_item item;
            if (external_bus != null) begin
                drive(external_bus, pins);
            end else begin
                item = new();
                start_item(item);
                item.pins = pins;
                finish_item(item);
            end
        endtask

        task command(bit [1:0] op, key_t key, value_t value = '0);
            send('{valid:1, op:op, key:key, value:value, default:0});
        endtask

        task body();
            value_t value;
            send('{reset:1, default:0});
            command(3, 0);
            command(0, key_t'(4), '1);
            command(0, key_t'(2), value_t'(2));
            command(0, key_t'(8), value_t'(8));
            command(0, key_t'(6), value_t'(6));
            command(0, key_t'(7), value_t'(7));
            command(1, key_t'(4));
            command(3, key_t'(5));
            command(2, key_t'(7));
            send('{reset:1, default:0});
            for (int i = 0; i < DEPTH; i++)
                command(0, key_t'(i), value_t'(i));
            command(0, '1);
            command(0, 0, '1);
            for (int i = 0; i < DEPTH; i++)
                command(1, key_t'(i));
            repeat (400) begin
                value = '0;
                for (int j = 0; j < $bits(value_t); j += 32)
                    value |= value_t'($urandom) << j;
                command(2'($urandom), key_t'($urandom_range(2*DEPTH)), value);
            end
            send();
        endtask
    endclass

    class bst_vip_driver extends uvm_driver #(bst_vip_item);
        `uvm_component_utils(bst_vip_driver)
        virtual bst_vip_if vif;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        task run_phase(uvm_phase phase);
            forever begin
                seq_item_port.get_next_item(req);
                drive(vif, req.pins);
                seq_item_port.item_done();
            end
        endtask
    endclass

    `include "bst_vip_scoreboard.svh"

    class bst_vip_agent extends uvm_agent;
        `uvm_component_utils(bst_vip_agent)
        virtual bst_vip_if vif;
        bst_vip_driver driver;
        uvm_sequencer #(bst_vip_item) sequencer;
        bst_vip_scoreboard scoreboard;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual bst_vip_if)::get(this, "", "vif", vif))
                `uvm_fatal("CONFIG", "Missing BST interface")
            scoreboard = bst_vip_scoreboard::type_id::create("scoreboard", this);
            scoreboard.vif = vif;
            if (get_is_active() == UVM_ACTIVE) begin
                driver = bst_vip_driver::type_id::create("driver", this);
                driver.vif = vif;
                sequencer = new("sequencer", this);
            end
        endfunction
        function void connect_phase(uvm_phase phase);
            if (driver != null)
                driver.seq_item_port.connect(sequencer.seq_item_export);
        endfunction
    endclass

    class bst_vip_test extends uvm_test;
        `uvm_component_utils(bst_vip_test)
        bst_vip_agent agent;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            agent = bst_vip_agent::type_id::create("agent", this);
        endfunction
        task run_phase(uvm_phase phase);
            bst_vip_sequence seq = new();
            phase.raise_objection(this);
            if (agent.get_is_active() == UVM_PASSIVE) begin
                if (agent.driver != null || agent.sequencer != null)
                    `uvm_fatal("PASSIVE", "Passive agent created a driver or sequencer")
                seq.external_bus = agent.vif;
            end
            seq.start(agent.sequencer);
            phase.drop_objection(this);
        endtask
    endclass

    class bst_vip_passive_test extends bst_vip_test;
        `uvm_component_utils(bst_vip_passive_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            uvm_config_db#(uvm_active_passive_enum)::set(this, "agent", "is_active", UVM_PASSIVE);
            super.build_phase(phase);
        endfunction
    endclass
endpackage
