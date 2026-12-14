package sa_vip_pkg;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import sa_vip_params::*;
    `include "uvm_macros.svh"

    class sa_vip_item extends uvm_sequence_item;
        `uvm_object_utils(sa_vip_item)
        pins_t pins;
        function new(string name = "item");
            super.new(name);
        endfunction
    endclass

    class sa_vip_sequence extends uvm_sequence #(sa_vip_item);
        `uvm_object_utils(sa_vip_sequence)
        virtual sa_vip_if external_bus;
        function new(string name = "seq");
            super.new(name);
        endfunction

        task send(pins_t pins = '0);
            sa_vip_item item;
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

        task load_matrix(bit limits, bit gaps);
            pins_t pins;
            send('{start:1, default:0});
            repeat (REDUCTION) begin
                pins = '0;
                pins.weight_valid = 1;
                for (int offset = 0; offset < $bits(weights_t); offset += 32)
                    pins.weights |= weights_t'($urandom) << offset;
                if (limits)
                    pins.weights = {COLS{SIGNED_MODE ? (WW'(1) << (WW-1)) : {WW{1'b1}}}};
                repeat (ROWS) begin
                    if (gaps && bit'($urandom)) send();
                    send(pins);
                end
            end
            repeat (ACT_BEATS) begin
                pins = '0;
                pins.act_valid = 1;
                for (int offset = 0; offset < $bits(activations_t); offset += 32)
                    pins.activations |= activations_t'($urandom) << offset;
                if (limits)
                    pins.activations = {ROWS{SIGNED_MODE ? (DW'(1) << (DW-1)) : {DW{1'b1}}}};
                if (gaps) send();
                send(pins);
            end
        endtask

        task body();
            send('{reset:1, default:0});
            send('{start:1, default:0});
            send('{reset:1, default:0});
            load_matrix(0, 0);
            send('{start:1, default:0});
            send('{reset:1, default:0});
            load_matrix(0, 0);
            repeat (LATENCY+1) send();
            send('{reset:1, default:0});
            for (int job = 0; job < 6; job++) begin
                load_matrix(job == 0, job[0]);
                repeat (LATENCY) send('{result_ready:1, default:0});
                repeat (ROWS) begin
                    if (job[0]) repeat ($urandom_range(4, 1)) send();
                    send('{result_ready:1, default:0});
                end
                send();
            end
        endtask
    endclass

    class sa_vip_driver extends uvm_driver #(sa_vip_item);
        `uvm_component_utils(sa_vip_driver)
        virtual sa_vip_if vif;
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

    `include "sa_vip_scoreboard.svh"

    class sa_vip_agent extends uvm_agent;
        `uvm_component_utils(sa_vip_agent)
        virtual sa_vip_if vif;
        sa_vip_driver driver;
        uvm_sequencer #(sa_vip_item) sequencer;
        sa_vip_scoreboard scoreboard;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual sa_vip_if)::get(this, "", "vif", vif))
                `uvm_fatal("CONFIG", "Missing systolic array interface")
            scoreboard = sa_vip_scoreboard::type_id::create("scoreboard", this);
            scoreboard.vif = vif;
            if (get_is_active() == UVM_ACTIVE) begin
                driver = sa_vip_driver::type_id::create("driver", this);
                driver.vif = vif;
                sequencer = new("sequencer", this);
            end
        endfunction
        function void connect_phase(uvm_phase phase);
            if (driver != null)
                driver.seq_item_port.connect(sequencer.seq_item_export);
        endfunction
    endclass

    class sa_vip_test extends uvm_test;
        `uvm_component_utils(sa_vip_test)
        sa_vip_agent agent;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            agent = sa_vip_agent::type_id::create("agent", this);
        endfunction
        task run_phase(uvm_phase phase);
            sa_vip_sequence seq = new();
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

    class sa_vip_passive_test extends sa_vip_test;
        `uvm_component_utils(sa_vip_passive_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            uvm_config_db#(uvm_active_passive_enum)::set(this, "agent", "is_active", UVM_PASSIVE);
            super.build_phase(phase);
        endfunction
    endclass
endpackage
