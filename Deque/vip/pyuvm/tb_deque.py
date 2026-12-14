from collections import deque

import cocotb
from cocotb.triggers import ReadOnly, RisingEdge
from Utils.vip.pyuvm import pin_agent


class DequeMonitor(pin_agent.Monitor):
    async def run_phase(self):
        dut = self.cfg.dut
        while True:
            await RisingEdge(dut.clk)
            pins = {name: int(getattr(dut, name).value) for name in self.cfg.inputs}
            before = self.cfg.sample() if pins["rst_n"] else None
            await ReadOnly()
            self.ap.write((pins, before, self.cfg.sample()))


class DequeScoreboard(pin_agent.Scoreboard):
    def build_phase(self):
        super().build_phase()
        self.model = deque()

    def check_outputs(self, pins, outputs):
        full = len(self.model) == self.cfg.depth
        ready = bool(pins["rst_n"]) and (not full if pins["push"] else bool(self.model))
        data = self.model[-1 if pins["back"] else 0] if self.model else 0
        expected = dict(empty=not self.model, full=full, ready=ready, data_out=data)
        assert outputs == expected, f"{pins}: expected {expected}, sampled {outputs}"
        return ready

    def write(self, transaction):
        pins, before, after = transaction
        if not pins["rst_n"]:
            self.model.clear()
            self.reset_seen = True
        else:
            assert self.reset_seen, "Missing initial reset"
            ready = self.check_outputs(pins, before)
            if ready and pins["valid"]:
                self.checked += 1
                if pins["push"]:
                    insert = self.model.append if pins["back"] else self.model.appendleft
                    insert(pins["data_in"])
                elif pins["back"]:
                    self.model.pop()
                else:
                    self.model.popleft()
        self.check_outputs(pins, after)


class DequeInterface(pin_agent.Interface):
    inputs = ("rst_n", "valid", "push", "back", "data_in")
    outputs = ("ready", "empty", "full", "data_out")
    reset_pin = "rst_n"
    reset_level = 0
    config_key = "deque_cfg"
    env_type = pin_agent.Environment
    agent_type = pin_agent.Agent
    driver_type = pin_agent.Driver
    monitor_type = DequeMonitor
    scoreboard_type = DequeScoreboard
    sequence_types = ()

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.depth = int(dut.DEPTH.value)
        self.width = len(dut.data_in)

    def sample(self):
        return {name: int(getattr(self.dut, name).value) for name in self.outputs}

    def requests(self):
        yield dict(rst_n=0)
        for side in (0, 1):
            yield dict(valid=1, back=side)
            for _ in range(self.depth + 1):
                yield dict(valid=1, push=1, back=side, data_in=self.rng.getrandbits(self.width))
            yield dict(back=side)
            yield dict(back=1 - side)
            for _ in range(self.depth + 1):
                yield dict(valid=1, back=1 - side)
                yield dict(valid=1, push=1, back=side, data_in=self.rng.getrandbits(self.width))
            yield dict(rst_n=0, valid=1, push=1)
        for _ in range(1000):
            yield dict(valid=int(self.rng.randrange(5) > 0), push=self.rng.randrange(2),
                       back=self.rng.randrange(2), data_in=self.rng.getrandbits(self.width))
        for _ in range(self.depth + 1):
            yield dict(valid=1)


@cocotb.test()
async def deque_vip_active_test(dut):
    await pin_agent.run(DequeInterface(dut, active=True))


@cocotb.test()
async def deque_vip_passive_test(dut):
    await pin_agent.run(DequeInterface(dut, active=False))
