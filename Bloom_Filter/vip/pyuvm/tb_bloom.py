import cocotb

from Utils.vip.pyuvm import pin_agent


class BloomScoreboard(pin_agent.Scoreboard):
    def build_phase(self):
        super().build_phase()
        self.seen_a = set()
        self.seen_b = set()

    def indices(self, key):
        crc = 0
        for i in reversed(range(self.cfg.width)):
            feedback = (crc >> 31) ^ ((key >> i) & 1)
            crc = (crc << 1) & 0xFFFFFFFF
            if feedback:
                crc ^= 0x04C11DB7
        return crc & self.cfg.mask, (crc >> 16) & self.cfg.mask

    def write(self, sample):
        pins, outputs = sample
        cleared = pins["rst"] or pins["clear"]
        valid = pins["query_en"] and not cleared
        a, b = self.indices(pins["query_key"])
        hit = valid and a in self.seen_a and b in self.seen_b
        expected = dict(result_valid=valid, possibly_present=hit)
        assert outputs == expected, f"{pins}: expected {expected}, got {outputs}"
        if valid:
            self.checked += 1
        if cleared:
            self.reset_seen = True
            self.seen_a.clear()
            self.seen_b.clear()
        elif pins["insert_en"]:
            a, b = self.indices(pins["insert_key"])
            self.seen_a.add(a)
            self.seen_b.add(b)


class BloomInterface(pin_agent.Interface):
    inputs = ("rst", "clear", "insert_en", "insert_key", "query_en", "query_key")
    outputs = ("result_valid", "possibly_present")
    config_key = "bloom_vip_cfg"
    env_type = pin_agent.Environment
    agent_type = pin_agent.Agent
    driver_type = pin_agent.Driver
    monitor_type = pin_agent.Monitor
    scoreboard_type = BloomScoreboard
    sequence_types = ()

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.width = len(dut.insert_key)
        self.mask = (1 << int(dut.INDEX_WIDTH.value)) - 1

    def requests(self):
        yield dict(rst=1)
        yield dict(insert_en=1, query_en=1)
        yield dict(insert_en=1, query_en=1)
        yield dict(clear=1, insert_en=1, query_en=1)
        yield dict(query_en=1)
        if self.width >= 7:
            yield dict(insert_en=1, insert_key=65)
            yield dict(insert_en=1, insert_key=70, query_en=1)
            yield dict(query_en=1)
        yield dict(rst=1, insert_en=1, query_en=1)
        for _ in range(20):
            yield dict(clear=1)
            keys = [self.rng.getrandbits(self.width) for _ in range(24)]
            for key in keys:
                yield dict(insert_en=1, insert_key=key, query_en=1,
                           query_key=self.rng.getrandbits(self.width))
            self.rng.shuffle(keys)
            for key in keys:
                yield dict(query_en=1, query_key=key)
        yield {}


@cocotb.test()
async def bloom_vip_active_test(dut):
    await pin_agent.run(BloomInterface(dut, active=True))


@cocotb.test()
async def bloom_vip_passive_test(dut):
    await pin_agent.run(BloomInterface(dut, active=False))
