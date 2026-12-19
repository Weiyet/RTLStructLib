import cocotb
from cocotb.triggers import ReadOnly, RisingEdge

from Utils.vip.pyuvm import pin_agent


class RadixMonitor(pin_agent.Monitor):
    async def run_phase(self):
        dut = self.cfg.dut
        while True:
            await RisingEdge(dut.clk)
            sample = None
            if not dut.rst.value:
                sample = {name: int(getattr(dut, name).value) for name in
                          self.cfg.inputs + ("req_ready", "rsp_valid", "count", "empty", "full")}
                if sample["rsp_valid"]:
                    for name in ("rsp_error", "rsp_key", "rsp_len", "rsp_value"):
                        sample[name] = int(getattr(dut, name).value)
            await ReadOnly()
            self.ap.write(sample)


class RadixScoreboard(pin_agent.Scoreboard):
    def build_phase(self):
        super().build_phase()
        self.routes = {}
        self.stalled = False

    def predict(self, pins):
        op = pins["req_op"]
        bits = format(pins["req_key"], f"0{self.cfg.width}b")
        length = pins["req_len"]
        if op == 3:
            prefix = max((s for s in self.routes if bits.startswith(s)), key=len, default=None)
        elif length <= self.cfg.width:
            prefix = bits[:length]
        else:
            prefix = None
        if prefix is None:
            return 1, 0, 0, 0
        if op == 0 and (prefix in self.routes or len(self.routes) < self.cfg.depth):
            self.routes[prefix] = pins["req_value"]
        if prefix not in self.routes:
            return 1, 0, 0, 0
        value = self.routes.pop(prefix) if op == 1 else self.routes[prefix]
        return 0, int(prefix.ljust(self.cfg.width, "0"), 2), len(prefix), value

    def write(self, pins):
        if pins is None:
            self.routes.clear()
            self.pending = None
            self.stalled = False
            self.reset_seen = True
            return
        assert pins["req_ready"] == (self.pending is None)
        assert not self.stalled or pins["rsp_valid"]
        if pins["rsp_valid"]:
            actual = tuple(pins[name] for name in ("rsp_error", "rsp_key", "rsp_len", "rsp_value"))
            assert actual == self.pending, f"expected {self.pending}, got {actual}"
            assert pins["count"] == len(self.routes)
            assert pins["full"] == (len(self.routes) == self.cfg.depth)
            assert pins["empty"] == (not self.routes)
            self.stalled = not pins["rsp_ready"]
            if not self.stalled:
                self.checked += 1
                self.pending = None
        elif pins["req_valid"] and pins["req_ready"]:
            self.pending = self.predict(pins)


class RadixInterface(pin_agent.Interface):
    inputs = ("rst", "req_valid", "req_op", "req_key", "req_len", "req_value", "rsp_ready")
    config_key = "radix_vip_cfg"
    env_type = pin_agent.Environment
    agent_type = pin_agent.Agent
    driver_type = pin_agent.Driver
    monitor_type = RadixMonitor
    scoreboard_type = RadixScoreboard
    sequence_types = ()

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.depth = int(dut.DEPTH.value)
        self.width = len(dut.req_key)

    async def drive(self, pins):
        for name in self.inputs:
            getattr(self.dut, name).value = pins.get(name, 0)
        await self.cycle()
        if not pins.get("req_valid"):
            return
        self.dut.req_valid.value = 0
        for _ in range(self.depth + 1):
            await self.cycle()
            if self.dut.rsp_valid.value:
                break
        else:
            raise AssertionError(f"Timeout for {pins}")
        for _ in range(self.rng.randrange(4)):
            await self.cycle()
        self.dut.rsp_ready.value = 1
        await self.cycle()
        self.dut.rsp_ready.value = 0

    def requests(self):
        width = self.width
        mask = (1 << width) - 1

        def command(op, key, length):
            return dict(req_valid=1, req_op=op, req_key=key & mask, req_len=length,
                        req_value=self.rng.getrandbits(len(self.dut.req_value)))

        yield dict(rst=1)
        for length in (width, 0, width // 2):
            yield command(0, mask, length)
        for length in (width, width // 2, 0):
            yield command(3, mask, 0)
            yield command(2, mask, length)
            yield command(1, mask, length)
        yield dict(rst=1)
        for i in range(self.depth):
            yield command(0, i, width)
        yield command(0, 0, 0)
        yield command(0, 0, width)
        for i in reversed(range(self.depth)):
            yield command(1, i, width)

        pool = [(self.rng.getrandbits(width), self.rng.randrange(width + 1))
                for _ in range(2 * self.depth)]
        for _ in range(400):
            key, length = self.rng.choice(pool)
            if self.rng.randrange(3) == 0:
                key = self.rng.getrandbits(width)
                length = self.rng.getrandbits(len(self.dut.req_len))
            yield command(self.rng.randrange(4), key, length)


@cocotb.test()
async def radix_vip_active_test(dut):
    await pin_agent.run(RadixInterface(dut, active=True))


@cocotb.test()
async def radix_vip_passive_test(dut):
    await pin_agent.run(RadixInterface(dut, active=False))
