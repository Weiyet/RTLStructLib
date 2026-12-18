import os
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge, Timer


@cocotb.test()
async def test_tcam(dut):
    depth = len(dut.match_vec)
    key_bits = len(dut.write_key)
    data_bits = len(dut.write_data)
    rng = random.Random(int(os.getenv("TB_SEED", "123")))
    entries = {}

    def check(query, error=False):
        matches = []
        if query is not None:
            for addr, (key, mask, _) in entries.items():
                if all(mask & (1 << i) or ((key >> i) & 1) == ((query >> i) & 1)
                       for i in range(key_bits)):
                    matches.append(addr)
            matches.sort()
        expected = dict(result_valid=query is not None, match=bool(matches),
                        multi_match=len(matches) > 1, match_vec=sum(1 << addr for addr in matches),
                        match_addr=matches[0] if matches else 0,
                        match_data=entries[matches[0]][2] if matches else 0,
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
        dut.write_key.value, dut.write_mask.value, dut.write_data.value = write or (0, 0, 0)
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
    ones = (1 << key_bits) - 1
    for addr in reversed(range(depth)):
        await cycle(ones, addr, (0, ones, addr % (1 << data_bits)))
    for addr in range(depth):
        await cycle(ones, addr, (1, 0, 1), invalidate=True)
    await cycle(ones)
    for i in range(key_bits):
        bit = 1 << i
        await cycle(None, 0, (ones, bit, 1))
        await cycle(ones ^ bit, 0, (ones, 0, 0))
        await cycle(ones ^ bit)

    # Every raw key, mask and query combination for small key widths.
    if key_bits <= 4:
        for key in range(ones + 1):
            for mask in range(ones + 1):
                await cycle(None, 0, (key, mask, 1))
                for query in range(ones + 1):
                    await cycle(query)

    # Overlapping /24, /16 and default routes. Priority follows slot order.
    if key_bits == 32 and depth >= 3:
        await cycle(None, 0, (0xC0A80100, 0xFF, 1))
        await cycle(None, 1, (0xC0A80000, 0xFFFF, 0))
        await cycle(None, 2, (0, ones, 1))
        await cycle(0xC0A80164)
        await cycle(0xC0A80201)
        await cycle(0x0A000001)
        await cycle(0xC0A80164, 0, (0, ones, 0))
        await cycle(0xC0A80201)

    for _ in range(500):
        addr = rng.getrandbits(len(dut.write_addr))
        key, mask = rng.getrandbits(key_bits), rng.getrandbits(key_bits)
        write = (key, mask, rng.getrandbits(data_bits)) if rng.randrange(2) else None
        query = rng.choice([None, 0, ones, key])
        if entries and rng.randrange(2):
            stored, ignored, _ = rng.choice(list(entries.values()))
            query = stored ^ (key & ignored)
        await cycle(query, addr, write, rng.randrange(4) == 0)
    await cycle(None, 0, (1, ones, 1))
    await cycle(1)
    await FallingEdge(dut.clk)
    dut.rst.value = 1
    await Timer(1, "ns")
    entries.clear()
    check(None)
    await cycle(1)
