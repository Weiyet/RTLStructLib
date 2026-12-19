import os
import random
from bisect import bisect_left
from itertools import permutations

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge

PUT, DELETE, FIND, LOWER_BOUND = range(4)


@cocotb.test()
async def test_binary_search_tree(dut):
    depth = int(dut.DEPTH.value)
    width = len(dut.req_key)
    mask = (1 << width) - 1
    rng = random.Random(int(os.getenv("TB_SEED", "123")))
    entries = {}

    def predict(op, key, value):
        if op == PUT and (key in entries or len(entries) < depth):
            entries[key] = value
        if op == LOWER_BOUND:
            ordered = sorted(entries)
            pos = bisect_left(ordered, key)
            key = ordered[pos] if pos < len(ordered) else None
        if key not in entries:
            return 1, 0, 0
        result = entries.pop(key) if op == DELETE else entries[key]
        return 0, key, result

    async def edge(reset=0, valid=0, op=0, key=0, value=0, ready=0):
        await FallingEdge(dut.clk)
        dut.rst.value = reset
        dut.req_valid.value = valid
        dut.req_op.value = op
        dut.req_key.value = key
        dut.req_value.value = value
        dut.rsp_ready.value = ready
        await RisingEdge(dut.clk)
        await ReadOnly()

    async def reset_tree():
        await edge(reset=1, valid=1, ready=1)
        entries.clear()
        assert not dut.req_ready.value and not dut.rsp_valid.value
        assert dut.empty.value and not dut.full.value and int(dut.count.value) == 0
        await edge()
        assert dut.req_ready.value and not dut.rsp_valid.value

    async def command(op, key, value=None, stalls=None):
        key &= mask
        if value is None:
            value = rng.getrandbits(len(dut.req_value))
        expected = predict(op, key, value)
        assert dut.req_ready.value
        await edge(valid=1, op=op, key=key, value=value)
        for _ in range(depth + 1):
            assert not dut.req_ready.value and not dut.rsp_valid.value
            await edge(op=op ^ 3, key=key ^ mask)
            if dut.rsp_valid.value:
                break
        else:
            raise AssertionError(f"Timeout on op={op} key={key}")
        stalls = rng.randrange(4) if stalls is None else stalls
        for cycle in range(stalls + 1):
            assert dut.rsp_valid.value and not dut.req_ready.value
            actual = tuple(int(x.value) for x in (dut.rsp_error, dut.rsp_key, dut.rsp_value))
            assert actual == expected, f"{op=} {key=} {expected=} {actual=} {entries=}"
            assert int(dut.count.value) == len(entries)
            assert int(dut.empty.value) == (not entries)
            assert int(dut.full.value) == (len(entries) == depth)
            await edge(ready=int(cycle == stalls))
        assert dut.req_ready.value and not dut.rsp_valid.value

    dut.rst.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start(start_high=False))
    # Keep a second request asserted through the previous response handshake.
    # A permanently ready consumer must still see each result for a full cycle.
    await reset_tree()
    await edge(valid=1, op=PUT, key=mask, value=1, ready=1)
    assert not dut.req_ready.value and not dut.rsp_valid.value
    await edge(valid=1, op=DELETE, key=mask, ready=1)
    assert dut.rsp_valid.value and not dut.req_ready.value and not dut.rsp_error.value
    assert int(dut.rsp_value.value) == 1 and int(dut.count.value) == 1
    await edge(valid=1, op=DELETE, key=mask, ready=1)
    assert dut.req_ready.value and not dut.rsp_valid.value
    await edge(valid=1, op=DELETE, key=mask, ready=1)
    assert not dut.req_ready.value and not dut.rsp_valid.value
    await edge(ready=1)
    assert dut.rsp_valid.value and not dut.rsp_error.value and dut.empty.value
    assert int(dut.rsp_key.value) == mask and int(dut.rsp_value.value) == 1
    await edge(ready=1)
    assert dut.req_ready.value and not dut.rsp_valid.value
    await reset_tree()
    # For four nodes, exhaust every insertion order and deletion target.
    if depth == 4 and width >= 3:
        for layout in permutations((1, 3, 5, 7)):
            for victim in layout:
                await reset_tree()
                for key in layout:
                    await command(PUT, key, stalls=0)
                await command(DELETE, victim, stalls=0)
                for key in range(8):
                    await command(LOWER_BOUND, key, stalls=0)
                await command(PUT, 0, stalls=0)
                for key in entries:
                    await command(FIND, key, stalls=0)
    # Root, direct successor and deep successor with its own right child.
    for layout in ([4, 2, 6, 7], [4, 2, 8, 6, 7], [8, 4, 2, 6, 5, 7]):
        await reset_tree()
        for key in layout:
            await command(PUT, key)
        await command(DELETE, 4, stalls=6)
        for key in range(10):
            await command(FIND, key)
            await command(LOWER_BOUND, key)
    await reset_tree()
    for key in range(depth):
        await command(PUT, key)
    await command(PUT, mask)
    await command(PUT, 0, 0)
    await command(FIND, 0)
    # Cancel an accepted lookup and a pending response independently.
    await edge(valid=1, op=FIND, key=mask)
    await reset_tree()
    await edge(valid=1, op=PUT, key=mask)
    await edge()
    assert dut.rsp_valid.value
    await reset_tree()
    for _ in range(400):
        key = rng.getrandbits(width)
        if entries and rng.randrange(3) == 0:
            key = rng.choice(list(entries))
        elif rng.randrange(2):
            key = rng.randrange(2 * depth + 1)
        await command(rng.randrange(4), key)
    for key in sorted(entries):
        await command(LOWER_BOUND, 0)
        await command(DELETE, key)
    await command(LOWER_BOUND, 0)
