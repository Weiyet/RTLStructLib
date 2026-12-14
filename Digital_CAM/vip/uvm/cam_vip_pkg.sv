package cam_vip_pkg;
    timeunit 1ns;
    timeprecision 1ps;
    import uvm_pkg::*;
    import cam_vip_params::*;
    `include "uvm_macros.svh"

    class cam_vip_item extends uvm_sequence_item;
        `uvm_object_utils(cam_vip_item)
        pins_t pins;
        function new(string name = "item");
            super.new(name);
        endfunction
    endclass

    class cam_vip_sequence extends uvm_sequence #(cam_vip_item);
        `uvm_object_utils(cam_vip_sequence)
        virtual cam_vip_if external_bus;
        function new(string name = "seq");
            super.new(name);
        endfunction

        task send(pins_t pins = '0);
            cam_vip_item item;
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
            for (int slot = DEPTH-1; slot >= 0; slot--)
                send('{write_en:1, addr:addr_t'(slot), data:data_t'(slot) + data_t'(1),
                       search_en:1, default:0});
            send('{search_en:1, default:0});
            for (int slot = 0; slot < DEPTH; slot++)
                send('{write_en:1, invalidate:1, addr:addr_t'(slot), search_en:1, default:0});
            send('{search_en:1, default:0});
            send('{write_en:1, addr:'1, key:'1, data:'1, default:0});
            send('{search_en:1, query:'1, invalidate:1, addr:'1, default:0});
            send('{write_en:1, key:'1, data:'1, default:0});
            send('{write_en:1, search_en:1, query:'1, default:0});
            send('{search_en:1, default:0});
            send('{reset:1, write_en:1, search_en:1, default:0});
            repeat (500) begin
                pins = '0;
                for (int offset = 0; offset < $bits(pins_t); offset += 32)
                    pins |= pins_t'($urandom) << offset;
                pins.reset = 0;
                if (bit'($urandom)) pins.key = key_t'($urandom_range(3));
                if (bit'($urandom)) pins.query = key_t'($urandom_range(3));
                send(pins);
            end
            send();
        endtask
    endclass

    class cam_vip_driver extends uvm_driver #(cam_vip_item);
        `uvm_component_utils(cam_vip_driver)
        virtual cam_vip_if vif;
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

    `include "cam_vip_scoreboard.svh"

    class cam_vip_agent extends uvm_agent;
        `uvm_component_utils(cam_vip_agent)
        virtual cam_vip_if vif;
        cam_vip_driver driver;
        uvm_sequencer #(cam_vip_item) sequencer;
        cam_vip_scoreboard scoreboard;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual cam_vip_if)::get(this, "", "vif", vif))
                `uvm_fatal("CONFIG", "Missing CAM interface")
            scoreboard = cam_vip_scoreboard::type_id::create("scoreboard", this);
            scoreboard.vif = vif;
            if (get_is_active() == UVM_ACTIVE) begin
                driver = cam_vip_driver::type_id::create("driver", this);
                driver.vif = vif;
                sequencer = new("sequencer", this);
            end
        endfunction
        function void connect_phase(uvm_phase phase);
            if (driver != null)
                driver.seq_item_port.connect(sequencer.seq_item_export);
        endfunction
    endclass

    class cam_vip_test extends uvm_test;
        `uvm_component_utils(cam_vip_test)
        cam_vip_agent agent;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            agent = cam_vip_agent::type_id::create("agent", this);
        endfunction
        task run_phase(uvm_phase phase);
            cam_vip_sequence seq = new();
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

    class cam_vip_passive_test extends cam_vip_test;
        `uvm_component_utils(cam_vip_passive_test)
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            uvm_config_db#(uvm_active_passive_enum)::set(this, "agent", "is_active", UVM_PASSIVE);
            super.build_phase(phase);
        endfunction
    endclass
endpackage
