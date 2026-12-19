import cocotb
from cocotb.triggers import ReadOnly, RisingEdge

from Utils.vip.pyuvm import pin_agent


class BstMonitor(pin_agent.Monitor):
    async def run_phase(self):
        dut = self.cfg.dut
        while True:
            await RisingEdge(dut.clk)
            if dut.rst.value:
                sample = None
            else:
                sample = {name: int(getattr(dut, name).value) for name in
                          self.cfg.inputs + ("req_ready", "rsp_valid", "count", "empty", "full")}
                if sample["rsp_valid"]:
                    for name in ("rsp_error", "rsp_key", "rsp_value"):
                        sample[name] = int(getattr(dut, name).value)
            await ReadOnly()
            self.ap.write(sample)


class BstScoreboard(pin_agent.Scoreboard):
    def build_phase(self):
        super().build_phase()
        self.entries = {}
        self.stalled = False

    def predict(self, pins):
        op, key = pins["req_op"], pins["req_key"]
        if op == 0 and (key in self.entries or len(self.entries) < self.cfg.depth):
            self.entries[key] = pins["req_value"]
        if op == 3:
            key = min((k for k in self.entries if k >= key), default=None)
        if key not in self.entries:
            return 1, 0, 0
        value = self.entries.pop(key) if op == 1 else self.entries[key]
        return 0, key, value

    def write(self, pins):
        if pins is None:
            self.entries.clear()
            self.pending = None
            self.stalled = False
            self.reset_seen = True
            return
        assert pins["req_ready"] == (self.pending is None)
        assert not self.stalled or pins["rsp_valid"]
        if pins["rsp_valid"]:
            actual = pins["rsp_error"], pins["rsp_key"], pins["rsp_value"]
            assert actual == self.pending, f"expected {self.pending}, got {actual}"
            assert pins["count"] == len(self.entries)
            assert pins["full"] == (len(self.entries) == self.cfg.depth)
            assert pins["empty"] == (not self.entries)
            self.stalled = not pins["rsp_ready"]
            if not self.stalled:
                self.checked += 1
                self.pending = None
        elif pins["req_valid"] and pins["req_ready"]:
            self.pending = self.predict(pins)


class BstInterface(pin_agent.Interface):
    inputs = ("rst", "req_valid", "req_op", "req_key", "req_value", "rsp_ready")
    config_key = "bst_vip_cfg"
    env_type = pin_agent.Environment
    agent_type = pin_agent.Agent
    driver_type = pin_agent.Driver
    monitor_type = BstMonitor
    scoreboard_type = BstScoreboard
    sequence_types = ()

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.depth = int(dut.DEPTH.value)
        self.max_cycles = self.depth + 1
        self.mask = (1 << len(dut.req_key)) - 1

    async def drive(self, pins):
        for name in self.inputs:
            getattr(self.dut, name).value = pins.get(name, 0)
        await self.cycle()
        if not pins.get("req_valid"):
            return
        self.dut.req_valid.value = 0
        for _ in range(self.max_cycles):
            await self.cycle()
            if self.dut.rsp_valid.value:
                break
        else:
            raise AssertionError(f"Traversal timed out for {pins}")
        for _ in range(self.rng.randrange(4)):
            await self.cycle()
        self.dut.rsp_ready.value = 1
        await self.cycle()
        self.dut.rsp_ready.value = 0

    def requests(self):
        def command(op, key):
            return dict(req_valid=1, req_op=op, req_key=key & self.mask,
                        req_value=self.rng.getrandbits(len(self.dut.req_value)))

        yield dict(rst=1)
        for key in (4, 2, 8, 6, 7):
            yield command(0, key)
        yield command(1, 4)
        for key in range(10):
            yield command(3, key)
        yield dict(rst=1)
        for key in reversed(range(self.depth)):
            yield command(0, key)
        yield command(0, self.mask)
        yield command(0, 0)
        for key in range(self.depth):
            yield command(1, key)
        for _ in range(400):
            yield command(self.rng.randrange(4), self.rng.randrange(2 * self.depth + 1))


@cocotb.test()
async def bst_vip_active_test(dut):
    await pin_agent.run(BstInterface(dut, active=True))


@cocotb.test()
async def bst_vip_passive_test(dut):
    await pin_agent.run(BstInterface(dut, active=False))
