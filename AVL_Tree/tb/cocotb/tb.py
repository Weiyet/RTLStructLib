import os
import random
from bisect import bisect_left
from itertools import permutations

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge

PUT, DELETE, FIND, LOWER_BOUND = range(4)


def check_tree(dut, entries, depth):
    """Reconstruct the live tree without relying on the DUT's height arithmetic."""
    seen = set()

    def visit(slot, lower, upper):
        if slot == depth:
            return 0
        assert 0 <= slot < depth and slot not in seen, f"Bad link to slot {slot}"
        seen.add(slot)
        key = int(dut.keys[slot].value)
        assert lower < key < upper, f"Key {key} outside ({lower}, {upper})"
        assert int(dut.values[slot].value) == entries[key]
        left = visit(int(dut.left[slot].value), lower, key)
        right = visit(int(dut.right[slot].value), key, upper)
        assert abs(left - right) <= 1, f"Unbalanced key {key}: {left=} {right=}"
        expected = max(left, right) + 1
        assert int(dut.height[slot].value) == expected, f"Incorrect height at key {key}"
        return expected

    root = int(dut.root.value)
    height = visit(root, -1, 1 << len(dut.req_key))
    assert len(seen) == len(entries) == int(dut.count.value)
    assert int(dut.occupied.value) == sum(1 << slot for slot in seen)
    return height


@cocotb.test()
async def test_avl_tree(dut):
    depth = int(dut.DEPTH.value)
    width = len(dut.req_key)
    mask = (1 << width) - 1
    rng = random.Random(int(os.getenv("TB_SEED", "123")))
    entries = {}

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

    async def reset():
        await edge(reset=1, valid=1, ready=1)
        entries.clear()
        assert not dut.req_ready.value and not dut.rsp_valid.value
        check_tree(dut, entries, depth)
        await edge()
        assert dut.req_ready.value and not dut.rsp_valid.value

    async def command(op, key, stalls=0):
        key &= mask
        value = rng.getrandbits(len(dut.req_value))
        before = check_tree(dut, entries, depth)
        assert dut.req_ready.value
        await edge(valid=1, op=op, key=key, value=value)
        if op == PUT and (key in entries or len(entries) < depth):
            entries[key] = value
        target = key
        if op == LOWER_BOUND:
            ordered = sorted(entries)
            pos = bisect_left(ordered, key)
            target = ordered[pos] if pos < len(ordered) else None
        expected = (0, target, entries[target]) if target in entries else (1, 0, 0)
        if op == DELETE:
            entries.pop(key, None)
        # At most one descent and eight repair cycles per original level.
        limit = before + 1 if op in (FIND, LOWER_BOUND) else 9 * before + 1
        for _ in range(limit):
            assert not dut.req_ready.value
            await edge(op=op ^ 3, key=key ^ mask)
            if dut.rsp_valid.value:
                break
        else:
            raise AssertionError(f"Timeout {op=} {key=} {before=}")
        check_tree(dut, entries, depth)
        for cycle in range(stalls + 1):
            actual = tuple(int(x.value) for x in (dut.rsp_error, dut.rsp_key, dut.rsp_value))
            assert actual == expected, f"{op=} {key=} {expected=} {actual=}"
            assert dut.rsp_valid.value and not dut.req_ready.value
            assert int(dut.empty.value) == (not entries)
            assert int(dut.full.value) == (len(entries) == depth)
            await edge(ready=int(cycle == stalls))
        assert dut.req_ready.value and not dut.rsp_valid.value

    dut.rst.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start(start_high=False))
    if depth >= 3 and width >= 2:
        for order in ((3, 2, 1), (1, 2, 3), (3, 1, 2), (1, 3, 2)):
            await reset()
            for key in order:
                await command(PUT, key)
            assert int(dut.keys[int(dut.root.value)].value) == 2
        # Cancel a double rotation after its first link rewrite.
        await reset()
        await command(PUT, 3)
        await command(PUT, 1)
        await edge(valid=1, op=PUT, key=2)
        for _ in range(7):
            await edge()
        assert not dut.rsp_valid.value
        await reset()
    if depth >= 4 and width >= 3:
        for order, victim in (((4, 2, 5, 1), 5), ((2, 1, 4, 5), 1),
                              ((4, 2, 5, 3), 5), ((2, 1, 4, 3), 1)):
            await reset()
            for key in order:
                await command(PUT, key)
            await command(DELETE, victim, stalls=3)
    if depth >= 12 and width >= 4:
        # Removing 7 moves its successor 8, then needs a right-left repair
        # at 9 and a left-right repair at 8 on the same return path.
        await reset()
        for key in (7, 1, 11, 6, 8, 2, 9, 10, 3, 0, 5, 4):
            await command(PUT, key)
        await command(DELETE, 7, stalls=3)
        assert int(dut.keys[int(dut.root.value)].value) == 5
    if depth == 4 and width >= 3:
        for order in permutations((1, 3, 5, 7)):
            for victim in order:
                await reset()
                for key in order:
                    await command(PUT, key)
                await command(DELETE, victim)
                await command(PUT, 0)
                for key in range(8):
                    await command(LOWER_BOUND, key)
    await reset()
    for key in range(depth):
        await command(PUT, key)
    dut._log.info("Height after sorted inserts: %d", check_tree(dut, entries, depth))
    await command(PUT, mask)
    await command(PUT, 0)
    for key in sorted(entries):
        await command(DELETE, key)
    for _ in range(500):
        key = rng.getrandbits(width)
        if entries and rng.randrange(3) == 0:
            key = rng.choice(list(entries))
        elif rng.randrange(2):
            key = rng.randrange(2 * depth + 1)
        await command(rng.randrange(4), key, stalls=rng.randrange(4))
    while entries:
        await command(DELETE, int(dut.keys[int(dut.root.value)].value))
    await command(LOWER_BOUND, 0)
