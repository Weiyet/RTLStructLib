package cll_vip_pkg;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import cll_vip_params::*;
    `include "uvm_macros.svh"

    class cll_vip_item extends uvm_sequence_item;
        `uvm_object_utils(cll_vip_item)
        bit [2:0] op;
        addr_t addr;
        data_t data;
        bit abort_request;
        function new(string name = "item");
            super.new(name);
        endfunction
    endclass

    class cll_vip_sequence extends uvm_sequence #(cll_vip_item);
        `uvm_object_utils(cll_vip_sequence)
        function new(string name = "seq");
            super.new(name);
        endfunction

        task send(bit [2:0] op, addr_t addr, data_t data = 0, bit abort_request = 0);
            cll_vip_item item = new();
            start_item(item);
            item.op = op;
            item.addr = addr;
            item.data = data;
            item.abort_request = abort_request;
            finish_item(item);
        endtask

        task read_pool();
            for (int addr = 0; addr < CAPACITY; addr++)
                send(READ_ADDR, addr_t'(addr));
        endtask

        task body();
            data_t value;
            send(READ_ADDR, NIL);
            send(INSERT_ADDR, 0, 1);
            send(INSERT_ADDR, NIL, 1);
            send(READ_ADDR, 0);
            send(DELETE_ADDR, 0);
            send(READ_ADDR, 0);
            send(4, 0);
            send(6, 0);
            for (int index = 0; index < CAPACITY; index++)
                send(INSERT_INDEX, NIL, data_t'(index % 3));
            send(INSERT_ADDR, NIL);
            read_pool();
            send(DELETE_VALUE, 0, 0);
            send(INSERT_INDEX, 0, '1);
            read_pool();
            send(DELETE_INDEX, addr_t'(CAPACITY-1));
            send(INSERT_ADDR, 0, 1);
            read_pool();
            send(DELETE_VALUE, 0, 1, 1);
            read_pool();
            repeat (300) begin
                value = 0;
                for (int offset = 0; offset < $bits(data_t); offset += 32)
                    value |= data_t'($urandom) << offset;
                send(3'($urandom), addr_t'($urandom), value);
            end
            read_pool();
        endtask
    endclass

    class cll_vip_driver extends uvm_driver #(cll_vip_item);
        `uvm_component_utils(cll_vip_driver)
        virtual cll_vip_if vif;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        task run_phase(uvm_phase phase);
            forever begin
                seq_item_port.get_next_item(req);
                vif.issue(req.op, req.addr, req.data, req.abort_request);
                seq_item_port.item_done();
            end
        endtask
    endclass

    `include "cll_vip_scoreboard.svh"

    class cll_vip_agent extends uvm_agent;
        `uvm_component_utils(cll_vip_agent)
        cll_vip_driver driver;
        uvm_sequencer #(cll_vip_item) sequencer;
        cll_vip_scoreboard scoreboard;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            virtual cll_vip_if vif;
            super.build_phase(phase);
            if (!uvm_config_db#(virtual cll_vip_if)::get(this, "", "vif", vif))
                `uvm_fatal("CONFIG", "Missing circular list interface")
            scoreboard = cll_vip_scoreboard::type_id::create("scoreboard", this);
            scoreboard.vif = vif;
            if (get_is_active() == UVM_ACTIVE) begin
                driver = cll_vip_driver::type_id::create("driver", this);
                driver.vif = vif;
                sequencer = new("sequencer", this);
            end
        endfunction
        function void connect_phase(uvm_phase phase);
            if (driver != null)
                driver.seq_item_port.connect(sequencer.seq_item_export);
        endfunction
    endclass

    class cll_vip_test extends uvm_test;
        `uvm_component_utils(cll_vip_test)
        cll_vip_agent agent;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            agent = cll_vip_agent::type_id::create("agent", this);
        endfunction
        task run_phase(uvm_phase phase);
            cll_vip_sequence seq = new();
            phase.raise_objection(this);
            seq.start(agent.sequencer);
            phase.drop_objection(this);
        endtask
    endclass

    class cll_vip_passive_test extends cll_vip_test;
        `uvm_component_utils(cll_vip_passive_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            uvm_config_db#(uvm_active_passive_enum)::set(this, "agent", "is_active", UVM_PASSIVE);
            super.build_phase(phase);
        endfunction
        task run_phase(uvm_phase phase);
            virtual cll_vip_if vif;
            phase.raise_objection(this);
            if (agent.driver != null || agent.sequencer != null)
                `uvm_fatal("PASSIVE", "Passive agent created a driver or sequencer")
            vif = agent.scoreboard.vif;
            for (int index = 0; index < CAPACITY; index++)
                vif.issue(INSERT_INDEX, 0, data_t'(index));
            for (int addr = 0; addr < CAPACITY; addr++)
                vif.issue(READ_ADDR, addr_t'(addr), 0);
            repeat (CAPACITY) vif.issue(DELETE_INDEX, 0, 0);
            phase.drop_objection(this);
        endtask
    endclass
endpackage
