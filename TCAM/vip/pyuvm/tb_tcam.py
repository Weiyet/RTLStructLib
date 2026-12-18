import cocotb

from Utils.vip.pyuvm import pin_agent


class TcamScoreboard(pin_agent.Scoreboard):
    def build_phase(self):
        super().build_phase()
        self.entries = {}

    def write(self, sample):
        pins, outputs = sample
        if pins["rst"]:
            self.entries.clear()
            self.reset_seen = True
        lookup = pins["search_en"] and not pins["rst"]
        matches = []
        if lookup:
            self.checked += 1
            matches = [addr for addr, (key, mask, _) in self.entries.items()
                       if (key | mask) == (pins["search_key"] | mask)]
        winner = min(matches, default=0)
        addr = pins["write_addr"]
        update = not pins["rst"] and (pins["write_en"] or pins["invalidate"])
        error = update and addr >= self.cfg.depth
        expected = dict(result_valid=lookup, update_error=error,
                        match=bool(matches), multi_match=len(matches) > 1,
                        match_vec=sum(1 << slot for slot in matches),
                        match_addr=winner,
                        match_data=self.entries[winner][2] if matches else 0)
        assert outputs == expected, f"{pins}: expected {expected}, got {outputs}"
        if update and not error:
            if pins["invalidate"]:
                self.entries.pop(addr, None)
            else:
                self.entries[addr] = pins["write_key"], pins["write_mask"], pins["write_data"]


class TcamInterface(pin_agent.Interface):
    inputs = ("rst", "write_en", "invalidate", "write_addr", "write_key",
              "write_mask", "write_data", "search_en", "search_key")
    outputs = ("result_valid", "match", "multi_match", "match_vec",
               "match_addr", "match_data", "update_error")
    config_key = "tcam_vip_cfg"
    env_type = pin_agent.Environment
    agent_type = pin_agent.Agent
    driver_type = pin_agent.Driver
    monitor_type = pin_agent.Monitor
    scoreboard_type = TcamScoreboard
    sequence_types = ()

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.depth = len(dut.match_vec)

    def requests(self):
        key_width = len(self.dut.write_key)
        data_width = len(self.dut.write_data)
        addr_width = len(self.dut.write_addr)
        max_key = (1 << key_width) - 1
        max_data = (1 << data_width) - 1
        yield dict(rst=1)
        yield dict(write_en=1, write_addr=self.depth - 1, write_key=max_key)
        yield dict(write_en=1, write_mask=max_key, write_data=max_data)
        yield dict(search_en=1, search_key=max_key, write_en=1, write_mask=1)
        yield dict(search_en=1, search_key=1, invalidate=1)
        yield dict(search_en=1, search_key=max_key)
        for addr in reversed(range(self.depth)):
            yield dict(write_en=1, write_addr=addr, write_data=(addr+1) & max_data, search_en=1)
        for addr in range(self.depth):
            yield dict(write_en=1, invalidate=1, write_addr=addr, search_en=1)
        yield dict(search_en=1)
        yield dict(write_en=1, write_key=max_key, write_data=max_data)
        yield dict(search_en=1, search_key=max_key, write_en=1)
        yield dict(search_en=1)
        if self.depth < 1 << addr_width:
            yield dict(write_en=1, write_addr=self.depth, search_en=1)
            yield dict(invalidate=1, write_addr=self.depth, search_en=1)
        yield dict(rst=1, write_en=1, search_en=1)
        yield dict(search_en=1)
        for _ in range(500):
            key = self.rng.getrandbits(key_width)
            mask = self.rng.getrandbits(key_width)
            addr = self.rng.getrandbits(addr_width)
            yield dict(write_addr=addr, write_en=1, write_key=key, write_mask=mask,
                       write_data=self.rng.getrandbits(data_width),
                       search_en=self.rng.randrange(2), search_key=key)
            yield dict(search_en=1, search_key=key ^ mask, write_addr=addr,
                       invalidate=self.rng.randrange(2))
        yield {}


@cocotb.test()
async def tcam_vip_active_test(dut):
    await pin_agent.run(TcamInterface(dut, active=True))


@cocotb.test()
async def tcam_vip_passive_test(dut):
    await pin_agent.run(TcamInterface(dut, active=False))
