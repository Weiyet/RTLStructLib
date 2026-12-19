import os
import random
from itertools import combinations

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge

PUT, DELETE, FIND, LPM = range(4)


def check_tree(dut, routes, depth, width):
    """Check reachable nodes, compressed edges, payloads and the free bitmap."""
    nil = 2 * depth - 1
    seen = set()
    actual = {}
    present = str(dut.present.value)

    def visit(slot, parent_len=-1, parent_key=0, side=0):
        if slot == nil:
            return
        assert 0 <= slot < nil and slot not in seen, f"Bad link to {slot}"
        seen.add(slot)
        key = int(dut.keys[slot].value)
        length = int(dut.lengths[slot].value)
        assert parent_len < length <= width
        assert (key >> (width - length)) << (width - length) == key
        if parent_len >= 0:
            assert key >> (width - parent_len) == parent_key >> (width - parent_len)
            assert (key >> (width - parent_len - 1)) & 1 == side
        left = int(dut.left[slot].value)
        right = int(dut.right[slot].value)
        if int(present[-slot - 1]):
            actual[key, length] = int(dut.values[slot].value)
        else:
            assert nil not in (left, right), f"Redundant branch at {key}/{length}"
        visit(left, length, key, 0)
        visit(right, length, key, 1)

    visit(int(dut.root.value))
    assert actual == routes
    assert int(dut.occupied.value) == sum(1 << slot for slot in seen)
    assert int(dut.count.value) == len(routes)


@cocotb.test()
async def test_radix_tree(dut):
    depth = int(dut.DEPTH.value)
    width = len(dut.req_key)
    mask = (1 << width) - 1
    max_len = (1 << len(dut.req_len)) - 1
    rng = random.Random(int(os.getenv("TB_SEED", "123")))
    routes = {}

    async def edge(reset=0, valid=0, op=0, key=0, length=0, value=0, ready=0):
        await FallingEdge(dut.clk)
        dut.rst.value = reset
        dut.req_valid.value = valid
        dut.req_op.value = op
        dut.req_key.value = key
        dut.req_len.value = length
        dut.req_value.value = value
        dut.rsp_ready.value = ready
        await RisingEdge(dut.clk)
        await ReadOnly()

    async def reset():
        await edge(reset=1, valid=1, ready=1)
        routes.clear()
        assert not dut.req_ready.value and not dut.rsp_valid.value
        check_tree(dut, routes, depth, width)
        await edge()
        assert dut.req_ready.value and not dut.rsp_valid.value

    async def command(op, key, length=0, stalls=0):
        key &= mask
        value = rng.getrandbits(len(dut.req_value))
        assert dut.req_ready.value
        await edge(valid=1, op=op, key=key, length=length, value=value)
        # Intervals provide an independent check of MSB-first prefix matching.
        if op == LPM:
            hits = [(n, base) for base, n in routes if base <= key < base + (1 << (width - n))]
            target = tuple(reversed(max(hits))) if hits else None
        elif length <= width:
            size = 1 << (width - length)
            target = (key - key % size, length)
            if op == PUT and (target in routes or len(routes) < depth):
                routes[target] = value
        else:
            target = None
        expected = (0, *target, routes[target]) if target in routes else (1, 0, 0, 0)
        if op == DELETE:
            routes.pop(target, None)
        for _ in range(depth + 1):
            assert not dut.req_ready.value
            await edge(valid=1, op=op ^ 3, key=key ^ mask, length=max_len)
            if dut.rsp_valid.value:
                break
        else:
            raise AssertionError(f"Timeout {op=} {key=} {length=}")
        check_tree(dut, routes, depth, width)
        for cycle in range(stalls + 1):
            actual = tuple(int(x.value) for x in (dut.rsp_error, dut.rsp_key, dut.rsp_len, dut.rsp_value))
            assert actual == expected, f"{op=} {key=} {length=} {expected=} {actual=}"
            assert dut.rsp_valid.value and not dut.req_ready.value
            assert int(dut.empty.value) == (not routes)
            assert int(dut.full.value) == (len(routes) == depth)
            await edge(ready=int(cycle == stalls))
        assert dut.req_ready.value and not dut.rsp_valid.value

    dut.rst.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start(start_high=False))
    await reset()
    if depth >= 2:
        # Reset while the new leaf is reserved and the fork is pending.
        await command(PUT, 0, width)
        await edge(valid=1, op=PUT, key=mask, length=width)
        await edge()
        assert not dut.rsp_valid.value
        await reset()
    await edge(valid=1, op=PUT)
    await edge()
    assert dut.rsp_valid.value
    await reset()
    for length in range(min(depth, width + 1)):
        await command(PUT, mask, length)
        await command(FIND, mask, length)
    for length in reversed(range(min(depth, width + 1))):
        await command(LPM, mask, max_len)
        await command(DELETE, mask, length)
    if width == 32 and depth >= 3:
        for key, length in ((0xC0A80100, 24), (0, 0), (0xC0A8FFFF, 16)):
            await command(PUT, key, length)
        for key, length in ((0xC0A801FE, 24), (0xC0A80000, 16), (mask, 0)):
            await command(LPM, 0xC0A80164, stalls=3)
            await command(DELETE, key, length)
        await command(LPM, 0xC0A80164)
    if depth == 4 and width == 3:
        # All subsets of up to four routes drawn from /0, /1 and /2.
        pool = [(i << (width - n), n) for n in range(3) for i in range(1 << n)]
        for size in range(depth + 1):
            for subset in combinations(pool, size):
                await reset()
                for key, length in reversed(subset):
                    await command(PUT, key, length)
                for key in range(8):
                    await command(LPM, key)
                for key, length in subset:
                    await command(DELETE, key, length)
    await reset()
    for i in range(depth):
        await command(PUT, i, width)
    await command(PUT, 0, 0)
    await command(PUT, 0, width)
    if max_len > width:
        for op in (PUT, DELETE, FIND):
            await command(op, 0, width + 1)
    for _ in range(500):
        key = rng.getrandbits(width)
        length = rng.randrange(width + 1)
        if routes and rng.randrange(2):
            base, length = rng.choice(list(routes))
            key = base | (key >> length)
        await command(rng.randrange(4), key, length, rng.randrange(4))
    while routes:
        await command(DELETE, *rng.choice(list(routes)))
    await command(LPM, mask)
