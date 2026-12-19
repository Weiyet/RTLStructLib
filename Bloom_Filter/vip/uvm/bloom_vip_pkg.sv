package bloom_vip_pkg;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import bloom_vip_params::*;
    `include "uvm_macros.svh"

    class bloom_vip_item extends uvm_sequence_item;
        `uvm_object_utils(bloom_vip_item)
        pins_t pins;
        function new(string name = "item");
            super.new(name);
        endfunction
    endclass

    class bloom_vip_sequence extends uvm_sequence #(bloom_vip_item);
        `uvm_object_utils(bloom_vip_sequence)
        virtual bloom_vip_if external_bus;
        function new(string name = "seq");
            super.new(name);
        endfunction

        task send(pins_t pins = '0);
            bloom_vip_item item;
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
            key_t last_key;
            send('{reset:1, default:0});
            send('{insert_en:1, query_en:1, default:0});
            send('{insert_en:1, query_en:1, default:0});
            send('{clear:1, insert_en:1, query_en:1, default:0});
            send('{insert_en:1, key:key_t'(65), query_en:1, default:0});
            send('{insert_en:1, key:key_t'(70), query_en:1, default:0});
            send('{query_en:1, default:0});
            send('{reset:1, insert_en:1, query_en:1, default:0});
            for (int i = 0; i < KEY_WIDTH; i++) begin
                send('{insert_en:1, key:key_t'(1) << i, default:0});
                send('{query_en:1, query:key_t'(1) << i, default:0});
            end
            last_key = 0;
            repeat (1000) begin
                pins = '0;
                for (int i = 0; i < $bits(pins_t); i += 32)
                    pins |= pins_t'($urandom) << i;
                pins.reset = 0;
                pins.clear = $urandom_range(63) == 0;
                if (bit'($urandom)) pins.query = last_key;
                if (pins.insert_en) last_key = pins.key;
                send(pins);
            end
            send();
        endtask
    endclass

    class bloom_vip_driver extends uvm_driver #(bloom_vip_item);
        `uvm_component_utils(bloom_vip_driver)
        virtual bloom_vip_if vif;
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

    `include "bloom_vip_scoreboard.svh"

    class bloom_vip_agent extends uvm_agent;
        `uvm_component_utils(bloom_vip_agent)
        virtual bloom_vip_if vif;
        bloom_vip_driver driver;
        uvm_sequencer #(bloom_vip_item) sequencer;
        bloom_vip_scoreboard scoreboard;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual bloom_vip_if)::get(this, "", "vif", vif))
                `uvm_fatal("CONFIG", "Missing Bloom filter interface")
            scoreboard = bloom_vip_scoreboard::type_id::create("scoreboard", this);
            scoreboard.vif = vif;
            if (get_is_active() == UVM_ACTIVE) begin
                driver = bloom_vip_driver::type_id::create("driver", this);
                driver.vif = vif;
                sequencer = new("sequencer", this);
            end
        endfunction
        function void connect_phase(uvm_phase phase);
            if (driver != null)
                driver.seq_item_port.connect(sequencer.seq_item_export);
        endfunction
    endclass

    class bloom_vip_test extends uvm_test;
        `uvm_component_utils(bloom_vip_test)
        bloom_vip_agent agent;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            agent = bloom_vip_agent::type_id::create("agent", this);
        endfunction
        task run_phase(uvm_phase phase);
            bloom_vip_sequence seq = new();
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

    class bloom_vip_passive_test extends bloom_vip_test;
        `uvm_component_utils(bloom_vip_passive_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            uvm_config_db#(uvm_active_passive_enum)::set(this, "agent", "is_active", UVM_PASSIVE);
            super.build_phase(phase);
        endfunction
    endclass
endpackage
