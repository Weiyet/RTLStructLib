import cocotb

from Utils.vip.pyuvm import pin_agent


class MatrixScoreboard(pin_agent.Scoreboard):
    def lane(self, word, index, width):
        value = (word >> (index * width)) & ((1 << width) - 1)
        if self.cfg.signed_math and value & (1 << (width - 1)):
            value -= 1 << width
        return value

    def expected_row(self):
        cfg = self.cfg
        packed = 0
        for col in range(cfg.cols):
            total = sum(self.activations[self.row][index] * self.weights[index][col]
                        for index in range(cfg.reduction))
            packed |= (total & ((1 << cfg.acc_width) - 1)) << (col * cfg.acc_width)
        return packed

    def accept_weight(self, word):
        cfg = self.cfg
        lanes = [self.lane(word, col, cfg.weight_width) for col in range(cfg.cols)]
        if self.beat % cfg.rows == 0:
            self.weights.append(lanes)
        else:
            assert self.weights[-1] == lanes, "Weight row changed during repetition"
        self.beat += 1
        if self.beat == cfg.rows * cfg.reduction:
            self.pending = "activations"
            self.beat = 0

    def accept_activation(self, word):
        cfg = self.cfg
        for row in range(cfg.rows):
            index = self.beat if cfg.input_skew else self.beat - row
            if 0 <= index < cfg.reduction:
                self.activations[row].append(self.lane(word, row, cfg.data_width))
        self.beat += 1
        if self.beat == cfg.act_beats:
            self.pending = "compute"
            self.remaining = cfg.latency

    def write(self, sample):
        pins, outputs = sample
        if not pins["rst_n"]:
            self.reset_seen = True
            self.pending = None
        elif self.pending is None:
            if pins["start"]:
                self.weights = []
                self.activations = [[] for _ in range(self.cfg.rows)]
                self.beat = 0
                self.pending = "weights"
        elif self.pending == "weights":
            if pins["weight_valid"]:
                self.accept_weight(pins["weight_data"])
        elif self.pending == "activations":
            if pins["act_valid"]:
                self.accept_activation(pins["act_data"])
        elif self.pending == "compute":
            self.remaining -= 1
            if self.remaining == 0:
                self.row = 0
                self.pending = "results"
        elif self.pending == "results":
            if pins["result_ready"]:
                self.row += 1
                if self.row == self.cfg.rows:
                    self.checked += 1
                    self.pending = "done"
        elif self.pending == "done":
            self.pending = None

        expected = dict(busy=self.pending not in (None, "done"),
                        done=self.pending == "done", weight_ready=self.pending == "weights",
                        act_ready=self.pending == "activations", result_valid=self.pending == "results",
                        result_data=self.expected_row() if self.pending == "results" else 0)
        assert outputs == expected, f"Phase {self.pending}: expected {expected}, sampled {outputs}"


class MatrixInterface(pin_agent.Interface):
    inputs = ("rst_n", "start", "weight_valid", "weight_data", "act_valid", "act_data", "result_ready")
    outputs = ("busy", "done", "weight_ready", "act_ready", "result_valid", "result_data")
    reset_pin = "rst_n"
    reset_level = 0
    config_key = "sa_vip_cfg"
    env_type = pin_agent.Environment
    agent_type = pin_agent.Agent
    driver_type = pin_agent.Driver
    monitor_type = pin_agent.Monitor
    scoreboard_type = MatrixScoreboard
    sequence_types = ()

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.rows = int(dut.ARRAY_ROWS.value)
        self.cols = int(dut.ARRAY_COLS.value)
        self.reduction = int(dut.K_DIM.value)
        self.data_width = int(dut.DATA_WIDTH.value)
        self.weight_width = int(dut.WEIGHT_WIDTH.value)
        self.acc_width = int(dut.ACC_WIDTH.value)
        self.input_skew = int(dut.INPUT_SKEW.value)
        self.signed_math = int(dut.SIGNED_MATH.value)
        self.act_beats = self.reduction + (0 if self.input_skew else self.rows - 1)
        tiles = (self.reduction + self.rows - 1) // self.rows
        self.latency = tiles * (3 * self.rows + self.cols)

    def word(self, lanes, width, limits):
        if not limits:
            return self.rng.getrandbits(lanes * width)
        value = 1 << (width - 1) if self.signed_math else (1 << width) - 1
        return sum(value << (index * width) for index in range(lanes))

    def load(self, limits=False, gaps=False):
        yield dict(start=1)
        for _ in range(self.reduction):
            weight = self.word(self.cols, self.weight_width, limits)
            for _ in range(self.rows):
                if gaps and self.rng.randrange(2):
                    yield {}
                yield dict(weight_valid=1, weight_data=weight)
        for _ in range(self.act_beats):
            if gaps:
                yield {}
            yield dict(act_valid=1, act_data=self.word(self.rows, self.data_width, limits))

    def requests(self):
        yield dict(rst_n=0)
        yield dict(start=1)
        yield dict(rst_n=0)
        yield from self.load()
        yield dict(start=1)
        yield dict(rst_n=0)
        yield from self.load()
        for _ in range(self.latency + 1):
            yield {}
        yield dict(rst_n=0)
        for job in range(6):
            yield from self.load(limits=job == 0, gaps=job % 2)
            for _ in range(self.latency):
                yield dict(result_ready=1)
            for _ in range(self.rows):
                if job % 2:
                    for _ in range(self.rng.randint(1, 4)):
                        yield {}
                yield dict(result_ready=1)
            yield {}


@cocotb.test()
async def sa_vip_active_test(dut):
    await pin_agent.run(MatrixInterface(dut, active=True))


@cocotb.test()
async def sa_vip_passive_test(dut):
    await pin_agent.run(MatrixInterface(dut, active=False))
