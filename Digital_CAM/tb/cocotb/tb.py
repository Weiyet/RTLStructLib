import os
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge, Timer


@cocotb.test()
async def test_digital_cam(dut):
    depth = len(dut.match_vec)
    key_bits = len(dut.write_key)
    data_bits = len(dut.write_data)
    rng = random.Random(int(os.getenv("TB_SEED", "123")))
    entries = {}

    def check(query, error=False):
        matches = sorted(addr for addr, (key, _) in entries.items() if key == query)
        expected = dict(result_valid=query is not None, match=bool(matches),
                        multi_match=len(matches) > 1, match_vec=sum(1 << addr for addr in matches),
                        match_addr=matches[0] if matches else 0,
                        match_data=entries[matches[0]][1] if matches else 0,
                        update_error=error)
        actual = {name: int(getattr(dut, name).value) for name in expected}
        assert actual == expected, f"query={query}, expected={expected}, got={actual}"

    async def cycle(query=None, addr=0, write=None, invalidate=False):
        await FallingEdge(dut.clk)
        dut.rst.value = 0
        dut.search_en.value = int(query is not None)
        dut.search_key.value = query or 0
        dut.write_en.value = int(write is not None)
        dut.write_addr.value = addr
        dut.write_key.value, dut.write_data.value = write or (0, 0)
        dut.invalidate.value = int(invalidate)
        await RisingEdge(dut.clk)
        await ReadOnly()
        check(query, (invalidate or write is not None) and addr >= depth)
        if addr < depth:
            if invalidate:
                entries.pop(addr, None)
            elif write is not None:
                entries[addr] = write

    dut.rst.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start(start_high=False))
    await RisingEdge(dut.clk)
    for addr in reversed(range(depth)):
        await cycle(0, addr, (0, addr % (1 << data_bits)))
    await cycle(0)
    for addr in range(depth):
        await cycle(0, addr, (1, 1), invalidate=True)
    await cycle(0)
    for bit in range(key_bits):
        await cycle(1 << bit, 0, (1 << bit, rng.getrandbits(data_bits)))
        await cycle(0)
        await cycle(1 << bit)
    for _ in range(500):
        addr = rng.getrandbits(len(dut.write_addr))
        key = rng.randrange(min(4, 1 << key_bits))
        write = (key, rng.getrandbits(data_bits)) if rng.randrange(2) else None
        await cycle(rng.choice([None, 0, 1, key]), addr, write, rng.randrange(4) == 0)
    await cycle(None, 0, (1, 1))
    await cycle(1)
    await FallingEdge(dut.clk)
    dut.rst.value = 1
    await Timer(1, "ns")
    entries.clear()
    check(None)
    await cycle(1)
