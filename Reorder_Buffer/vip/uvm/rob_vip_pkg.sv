package rob_vip_pkg;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import rob_vip_params::*;
    `include "uvm_macros.svh"

    class rob_vip_item extends uvm_sequence_item;
        `uvm_object_utils(rob_vip_item)
        pins_t pins;
        function new(string name = "item");
            super.new(name);
        endfunction
    endclass

    class rob_vip_sequence extends uvm_sequence #(rob_vip_item);
        `uvm_object_utils(rob_vip_sequence)
        virtual rob_vip_if external_bus;
        function new(string name = "seq");
            super.new(name);
        endfunction

        task send(pins_t pins = '0);
            rob_vip_item item;
            if (external_bus != null) begin
                @(negedge external_bus.clk);
                external_bus.pins = pins;
                @(posedge external_bus.clk);
                #2ns;
            end else begin
                item = new();
                start_item(item);
                item.pins = pins;
                finish_item(item);
            end
        endtask

        task body();
            pins_t pins;
            send('{reset:1, default:0});
            repeat (DEPTH+1) send('{allocate:1, default:0});
            for (int i = DEPTH-1; i >= 0; i--)
                send('{finish_valid:1, ticket:tag_t'(i), data:~data_t'(i),
                       ready:1, default:0});
            // Duplicate completion while stalled, then full-slot replacement.
            send('{finish_valid:1, default:0});
            send('{ready:1, allocate:1, default:0});
            repeat (DEPTH) send('{ready:1, default:0});
            send('{finish_valid:1, ticket:'0, ready:1, default:0});
            send('{flush:1, finish_valid:1, allocate:1, ready:1, default:0});
            send('{reset:1, default:0});
            repeat (DEPTH) send('{allocate:1, default:0});
            send('{flush:1, default:0});
            send('{allocate:1, default:0});
            send('{finish_valid:1, ticket:'0, default:0});
            send('{finish_valid:1, ticket:tag_t'(1) << INDEX_WIDTH, data:'1, default:0});
            send('{ready:1, default:0});
            // Complete successive batches in reverse order, including tag wrap.
            for (int batch = 0; batch < 20; batch++) begin
                if (batch == 0) send('{reset:1, default:0});
                repeat (DEPTH) send('{allocate:1, default:0});
                for (int i = DEPTH-1; i >= 0; i--) begin
                    pins = '0;
                    pins.finish_valid = 1;
                    pins.ticket = (tag_t'(batch) << INDEX_WIDTH) | tag_t'(i);
                    for (int bit_idx = 0; bit_idx < $bits(data_t); bit_idx += 32)
                        pins.data |= data_t'($urandom) << bit_idx;
                    send(pins);
                end
                repeat (DEPTH) begin
                    if (bit'($urandom)) send();
                    send('{ready:1, default:0});
                end
            end
            send();
        endtask
    endclass

    class rob_vip_driver extends uvm_driver #(rob_vip_item);
        `uvm_component_utils(rob_vip_driver)
        virtual rob_vip_if vif;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        task run_phase(uvm_phase phase);
            forever begin
                seq_item_port.get_next_item(req);
                @(negedge vif.clk);
                vif.pins = req.pins;
                @(posedge vif.clk);
                #2ns;
                seq_item_port.item_done();
            end
        endtask
    endclass

    `include "rob_vip_scoreboard.svh"

    class rob_vip_agent extends uvm_agent;
        `uvm_component_utils(rob_vip_agent)
        virtual rob_vip_if vif;
        rob_vip_driver driver;
        uvm_sequencer #(rob_vip_item) sequencer;
        rob_vip_scoreboard scoreboard;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual rob_vip_if)::get(this, "", "vif", vif))
                `uvm_fatal("CONFIG", "Missing ROB interface")
            scoreboard = rob_vip_scoreboard::type_id::create("scoreboard", this);
            scoreboard.vif = vif;
            if (get_is_active() == UVM_ACTIVE) begin
                driver = rob_vip_driver::type_id::create("driver", this);
                driver.vif = vif;
                sequencer = new("sequencer", this);
            end
        endfunction
        function void connect_phase(uvm_phase phase);
            if (driver != null)
                driver.seq_item_port.connect(sequencer.seq_item_export);
        endfunction
    endclass

    class rob_vip_test extends uvm_test;
        `uvm_component_utils(rob_vip_test)
        rob_vip_agent agent;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            agent = rob_vip_agent::type_id::create("agent", this);
        endfunction
        task run_phase(uvm_phase phase);
            rob_vip_sequence seq = new();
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

    class rob_vip_passive_test extends rob_vip_test;
        `uvm_component_utils(rob_vip_passive_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            uvm_config_db#(uvm_active_passive_enum)::set(this, "agent", "is_active", UVM_PASSIVE);
            super.build_phase(phase);
        endfunction
    endclass
endpackage
