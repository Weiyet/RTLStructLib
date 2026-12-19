import os
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge


def indices(key, index_width):
    dividend = key << 32
    while dividend.bit_length() > 32:
        dividend ^= 0x104C11DB7 << (dividend.bit_length() - 33)
    mask = (1 << index_width) - 1
    return dividend & mask, (dividend >> 16) & mask


@cocotb.test()
async def test_bloom_filter(dut):
    width = len(dut.insert_key)
    bits = int(dut.INDEX_WIDTH.value)
    rng = random.Random(int(os.getenv("TB_SEED", "123")))
    bank_a, bank_b, members = set(), set(), set()

    async def cycle(insert=None, query=None, clear=False, reset=False):
        await FallingEdge(dut.clk)
        dut.rst.value = int(reset)
        dut.clear.value = int(clear)
        dut.insert_en.value = int(insert is not None)
        dut.insert_key.value = insert or 0
        dut.query_en.value = int(query is not None)
        dut.query_key.value = query or 0
        await RisingEdge(dut.clk)
        await ReadOnly()
        valid = query is not None and not (clear or reset)
        a, b = indices(query or 0, bits)
        expected = valid and a in bank_a and b in bank_b
        hit = int(dut.possibly_present.value)
        assert int(dut.result_valid.value) == valid
        if valid and query in members:
            assert hit, f"False negative for {query:#x}"
        assert hit == expected, f"query={query} indices={a,b} expected={expected} got={hit}"
        if clear or reset:
            bank_a.clear()
            bank_b.clear()
            members.clear()
        elif insert is not None:
            a, b = indices(insert, bits)
            bank_a.add(a)
            bank_b.add(b)
            members.add(insert)
        return hit

    dut.rst.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start(start_high=False))
    await cycle(reset=True)
    assert not await cycle(0, 0)
    assert await cycle(0, 0)
    await cycle(0, 0, clear=True)
    assert not await cycle(query=0)
    if width >= 7 and bits == 6:
        await cycle(insert=65)
        assert not await cycle(insert=70, query=0)
        assert 0 not in members
        assert await cycle(query=0)
    for i in range(width):
        await cycle(clear=True)
        await cycle(insert=1 << i)
        assert await cycle(query=1 << i)
        await cycle(query=0)
    await cycle(0, 0, reset=True)
    await cycle(query=0)

    for _ in range(20):
        await cycle(clear=True)
        for _ in range(24):
            await cycle(rng.getrandbits(width), rng.getrandbits(width))
        for key in sorted(members):
            assert await cycle(query=key)

    if width == 32 and bits == 6:
        # Keys 0..63 cover both default banks. Even unseen keys now hit.
        await cycle(clear=True)
        for key in range(64):
            await cycle(insert=key)
        assert len(bank_a) == len(bank_b) == 64
        for key in range(128):
            assert await cycle(query=key)

        # Measure one workload without making a statistical pass threshold.
        await cycle(clear=True)
        keys = random.Random(123).sample(range(1 << width), 16 + 4096)
        for key in keys[:16]:
            await cycle(insert=key)
        positives = 0
        for key in keys[16:]:
            positives += await cycle(query=key)
        dut._log.info("Unseen keys reported present: %d/4096", positives)
    await cycle()
