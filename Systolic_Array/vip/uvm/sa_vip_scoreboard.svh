class sa_vip_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(sa_vip_scoreboard)
    virtual sa_vip_if vif;
    typedef enum {IDLE, WEIGHTS, ACTIVATIONS, COMPUTE, RESULTS, DONE} phase_t;
    phase_t state;
    weights_t weights[REDUCTION];
    bit [AW-1:0] sums[ROWS][COLS];
    int beat, remaining, row_index, checked;
    bit reset_seen;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void accumulate(activations_t word);
        int index;
        bit [DW-1:0] activation;
        bit [WW-1:0] weight;
        bit [AW-1:0] left, right;
        for (int row = 0; row < ROWS; row++) begin
            index = SKEW ? beat : beat - row;
            if (index < 0 || index >= REDUCTION) continue;
            activation = word[row*DW +: DW];
            left = SIGNED_MODE ? AW'($signed(activation)) : AW'(activation);
            for (int col = 0; col < COLS; col++) begin
                weight = weights[index][col*WW +: WW];
                right = SIGNED_MODE ? AW'($signed(weight)) : AW'(weight);
                sums[row][col] += left * right;
            end
        end
    endfunction

    function void advance(pins_t pins);
        if (pins.reset) begin
            state = IDLE;
            reset_seen = 1;
            return;
        end
        case (state)
            IDLE: if (pins.start) begin
                foreach (sums[row, col]) sums[row][col] = 0;
                state = WEIGHTS;
                beat = 0;
            end
            WEIGHTS: if (pins.weight_valid) begin
                if (beat % ROWS == 0)
                    weights[beat / ROWS] = pins.weights;
                else if (weights[beat / ROWS] != pins.weights)
                    `uvm_fatal("WEIGHTS", "Repeated weight row changed")
                beat++;
                if (beat == ROWS * REDUCTION) begin
                    state = ACTIVATIONS;
                    beat = 0;
                end
            end
            ACTIVATIONS: if (pins.act_valid) begin
                accumulate(pins.activations);
                beat++;
                if (beat == ACT_BEATS) begin
                    state = COMPUTE;
                    remaining = LATENCY;
                end
            end
            COMPUTE: begin
                remaining--;
                if (remaining == 0) begin
                    state = RESULTS;
                    row_index = 0;
                end
            end
            RESULTS: if (pins.result_ready) begin
                row_index++;
                if (row_index == ROWS) begin
                    state = DONE;
                    checked++;
                end
            end
            DONE: state = IDLE;
        endcase
    endfunction

    task run_phase(uvm_phase phase);
        bit [COLS*AW-1:0] expected;
        forever begin
            @(posedge vif.clk);
            advance(vif.pins);
            #1ns;
            if (!reset_seen) continue;
            if (vif.busy !== (state != IDLE && state != DONE) || vif.done !== (state == DONE) ||
                vif.weight_ready !== (state == WEIGHTS) || vif.act_ready !== (state == ACTIVATIONS) ||
                vif.result_valid !== (state == RESULTS))
                `uvm_fatal("PROTOCOL", $sformatf("Unexpected handshake in %s, beat %0d", state.name(), beat))
            expected = 0;
            if (state == RESULTS)
                for (int col = 0; col < COLS; col++)
                    expected[col*AW +: AW] = sums[row_index][col];
            if (vif.result_data !== expected)
                `uvm_fatal("MATRIX", $sformatf("row=%0d expected=%h actual=%h", row_index, expected, vif.result_data))
        end
    endtask

    function void check_phase(uvm_phase phase);
        if (checked == 0 || state != IDLE)
            `uvm_fatal("INCOMPLETE", "Expected completed matrices and idle interface")
        `uvm_info("RESULT", $sformatf("VIP PASSED: %0d transactions", checked), UVM_LOW)
    endfunction
endclass
