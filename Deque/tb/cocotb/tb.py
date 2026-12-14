import os
import random
from collections import deque

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer


@cocotb.test()
async def test_deque(dut):
    depth = int(dut.DEPTH.value)
    width = len(dut.data_in)
    rng = random.Random(int(os.environ["TB_SEED"]))
    model = deque()

    def check(push, back, reset):
        ready = not reset and (len(model) < depth if push else bool(model))
        expected = model[-1 if back else 0] if model else 0
        assert int(dut.ready.value) == ready
        assert int(dut.empty.value) == (len(model) == 0)
        assert int(dut.full.value) == (len(model) == depth)
        assert int(dut.data_out.value) == expected
        return ready

    async def step(push, back, valid=True, reset=False):
        await FallingEdge(dut.clk)
        value = rng.getrandbits(width)
        dut.rst_n.value = int(not reset)
        dut.valid.value = int(valid)
        dut.push.value = push
        dut.back.value = back
        dut.data_in.value = value
        await Timer(1, "ns")
        ready = check(push, back, reset)
        await RisingEdge(dut.clk)
        if reset:
            model.clear()
        elif valid and ready:
            if push:
                insert = model.append if back else model.appendleft
                insert(value)
            elif back:
                model.pop()
            else:
                model.popleft()
        await Timer(1, "ns")
        check(push, back, reset)
        dut.back.value = 1 - back
        await Timer(1, "ns")
        check(push, 1 - back, reset)

    dut.rst_n.value = 0
    dut.valid.value = 0
    cocotb.start_soon(Clock(dut.clk, 10, "ns").start(start_high=False))
    await RisingEdge(dut.clk)
    for side in (0, 1):
        await step(0, side)
        for _ in range(depth):
            await step(1, side)
        await step(1, 1 - side)
        await step(0, side, valid=False)
        for _ in range(2 * depth + 1):
            await step(0, 1 - side)
            await step(1, side)
        await step(0, side, reset=True)

    for _ in range(1000):
        await step(rng.randrange(2), rng.randrange(2), valid=rng.random() < 0.8)
    while model:
        await step(0, rng.randrange(2))
