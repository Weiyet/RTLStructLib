import cocotb

from Binary_Search_Tree.vip.pyuvm.tb_bst import BstInterface
from Utils.vip.pyuvm import pin_agent


class AvlInterface(BstInterface):
    config_key = "avl_vip_cfg"

    def __init__(self, dut, active):
        super().__init__(dut, active)
        self.max_cycles = 9 * self.depth + 1

    def requests(self):
        if self.depth >= 3 and self.mask >= 3:
            for order in ((3, 2, 1), (1, 2, 3), (3, 1, 2), (1, 3, 2)):
                yield dict(rst=1)
                for key in order:
                    yield dict(req_valid=1, req_op=0, req_key=key,
                               req_value=self.rng.getrandbits(len(self.dut.req_value)))
                for key in order:
                    yield dict(req_valid=1, req_op=2, req_key=key)
        yield from super().requests()


@cocotb.test()
async def avl_vip_active_test(dut):
    await pin_agent.run(AvlInterface(dut, active=True))


@cocotb.test()
async def avl_vip_passive_test(dut):
    await pin_agent.run(AvlInterface(dut, active=False))
