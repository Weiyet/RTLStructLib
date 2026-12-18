from collections import deque

import cocotb
from cocotb.triggers import ReadOnly, RisingEdge

from Utils.vip.pyuvm import pin_agent


class RobMonitor(pin_agent.Monitor):
    async def run_phase(self):
        dut = self.cfg.dut
        while True:
            await RisingEdge(dut.clk)
            pins = {name: int(getattr(dut, name).value) for name in self.cfg.inputs}
            # Ready, error and retirement describe the transfer at this edge.
            before = {name: int(getattr(dut, name).value) for name in self.cfg.outputs}
            await ReadOnly()
            self.ap.write((pins, before, int(dut.count.value)))


class RobScoreboard(pin_agent.Scoreboard):
    def build_phase(self):
        super().build_phase()
        self.order = deque()
        self.results = {}
        self.issued = 0

    def write(self, transaction):
        pins, actual, count = transaction
        active = not (pins["rst"] or pins["flush"])
        head = self.order[0] if self.order else None
        valid = active and head in self.results
        pop = valid and pins["retire_ready"]
        ready = active and (pop or len(self.order) < self.cfg.depth)
        tag = pins["complete_tag"]
        error = active and pins["complete_valid"] and (tag not in self.order or tag in self.results)
        ticket = self.cfg.ticket(self.issued)
        expected = dict(alloc_ready=ready, alloc_tag=ticket if ready else 0,
                        complete_error=error, retire_valid=valid, retire_tag=head if valid else 0,
                        retire_data=self.results[head] if valid else 0)
        assert actual == expected, f"{pins}: expected {expected}, got {actual}"
        if not active:
            self.order.clear()
            self.results.clear()
            if pins["rst"]:
                self.reset_seen = True
                self.issued = 0
        else:
            if pop:
                del self.results[self.order.popleft()]
                self.checked += 1
            if pins["complete_valid"] and not error:
                self.results[tag] = pins["complete_data"]
            if pins["alloc_valid"] and ready:
                self.order.append(ticket)
                self.issued += 1
        assert count == len(self.order)


class RobInterface(pin_agent.Interface):
    inputs = ("rst", "flush", "alloc_valid", "complete_valid", "complete_tag",
              "complete_data", "retire_ready")
    outputs = ("alloc_ready", "alloc_tag", "complete_error", "retire_valid",
               "retire_tag", "retire_data")
    config_key = "rob_vip_cfg"
    env_type = pin_agent.Environment
    agent_type = pin_agent.Agent
    driver_type = pin_agent.Driver
    monitor_type = RobMonitor
    scoreboard_type = RobScoreboard
    sequence_types = ()

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.depth = int(dut.DEPTH.value)
        self.width = len(dut.complete_data)
        self.index_bits = max(1, (self.depth - 1).bit_length())
        self.tag_mask = (1 << len(dut.alloc_tag)) - 1

    def ticket(self, number):
        generation, slot = divmod(number, self.depth)
        return ((generation << self.index_bits) | slot) & self.tag_mask

    def requests(self):
        yield dict(rst=1)
        for _ in range(self.depth):
            yield dict(alloc_valid=1)
        yield dict(flush=1, alloc_valid=1, complete_valid=1, retire_ready=1)
        yield dict(alloc_valid=1)
        yield dict(complete_valid=1, complete_tag=0)
        yield dict(complete_valid=1, complete_tag=self.ticket(self.depth), complete_data=1)
        yield dict(retire_ready=1, alloc_valid=1)
        yield dict(rst=1)
        for batch in range(24):
            for _ in range(self.depth + 1):
                yield dict(alloc_valid=1)
            slots = list(range(self.depth))
            self.rng.shuffle(slots)
            for slot in slots:
                tag = self.ticket(batch * self.depth + slot)
                yield dict(complete_valid=1, complete_tag=tag,
                           complete_data=self.rng.getrandbits(self.width))
                yield dict(complete_valid=1, complete_tag=tag)
            for _ in slots:
                if self.rng.randrange(2):
                    yield {}
                yield dict(retire_ready=1)
        for _ in range(500):
            yield dict(alloc_valid=self.rng.randrange(2), retire_ready=self.rng.randrange(2),
                       complete_valid=1, complete_tag=self.rng.randrange(self.tag_mask + 1),
                       complete_data=self.rng.getrandbits(self.width), flush=self.rng.randrange(32) == 0)
        yield dict(flush=1)
        yield {}


@cocotb.test()
async def rob_vip_active_test(dut):
    await pin_agent.run(RobInterface(dut, active=True))


@cocotb.test()
async def rob_vip_passive_test(dut):
    await pin_agent.run(RobInterface(dut, active=False))
