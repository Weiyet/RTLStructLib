import os
import random
from collections import OrderedDict

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ReadOnly, RisingEdge, Timer


@cocotb.test()
async def test_reorder_buffer(dut):
    depth = int(dut.DEPTH.value)
    width = len(dut.complete_data)
    index_bits = max(1, (depth - 1).bit_length())
    tag_mask = (1 << len(dut.alloc_tag)) - 1
    rng = random.Random(int(os.getenv("TB_SEED", "123")))
    pending = OrderedDict()
    issued = 0
    retired = 0

    async def cycle(allocate=False, ticket=None, data=0, ready=False, flush=False, reset=False):
        nonlocal issued, retired
        await FallingEdge(dut.clk)
        dut.rst.value = int(reset)
        dut.flush.value = int(flush)
        dut.alloc_valid.value = int(allocate)
        dut.complete_valid.value = int(ticket is not None)
        dut.complete_tag.value = ticket or 0
        dut.complete_data.value = data
        dut.retire_ready.value = int(ready)
        await Timer(2, "ns")

        active = not (reset or flush)
        first = next(iter(pending), None)
        valid = active and first is not None and pending[first] is not None
        pop = valid and ready
        can_alloc = active and (len(pending) < depth or pop)
        generation, slot = divmod(issued, depth)
        next_tag = ((generation << index_bits) | slot) & tag_mask
        error = active and ticket is not None and (ticket not in pending or pending[ticket] is not None)
        expected = dict(alloc_ready=can_alloc, alloc_tag=next_tag if can_alloc else 0,
                        complete_error=error, retire_valid=valid, retire_tag=first if valid else 0,
                        retire_data=pending[first] if valid else 0)
        actual = {name: int(getattr(dut, name).value) for name in expected}
        assert actual == expected, f"ticket={ticket} pending={pending} expected={expected} got={actual}"
        await RisingEdge(dut.clk)
        if not active:
            pending.clear()
            if reset:
                issued = 0
        else:
            if ticket is not None and not error:
                pending[ticket] = data
            if pop:
                pending.popitem(last=False)
                retired += 1
            if can_alloc and allocate:
                pending[next_tag] = None
                issued += 1
        await ReadOnly()
        assert int(dut.count.value) == len(pending)

    dut.rst.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start(start_high=False))
    await cycle(reset=True)
    # Fill, complete youngest first, then stall the head and replace it.
    for _ in range(depth):
        await cycle(allocate=True)
    for tag in reversed(list(pending)):
        await cycle(ticket=tag, data=rng.getrandbits(width), ready=True)
    for _ in range(4):
        await cycle(allocate=True, ticket=0)
    await cycle(allocate=True, ticket=0, ready=True)
    await cycle(ticket=0, ready=True)
    await cycle(reset=True)

    # Flush every possible occupancy and reissue the same physical slot.
    for size in range(1, depth + 1):
        for _ in range(size):
            await cycle(allocate=True)
        stale = next(iter(pending))
        await cycle(ticket=stale, data=1)
        await cycle(allocate=True, ticket=stale, ready=True, flush=True)
        for _ in range(depth):
            await cycle(allocate=True)
        await cycle(ticket=stale, ready=True)
        await cycle(flush=True)

    for _ in range(1500):
        ticket = rng.choice([None, rng.randrange(tag_mask + 1)])
        if pending and rng.randrange(4):
            ticket = rng.choice(list(pending))
        await cycle(bool(rng.randrange(2)), ticket, rng.getrandbits(width),
                    bool(rng.randrange(2)), flush=rng.randrange(80) == 0)
    for _ in range(2 * depth):
        if not pending:
            break
        tag = next(iter(pending))
        await cycle(ticket=tag if pending[tag] is None else None, ready=True)
    assert retired and not pending
