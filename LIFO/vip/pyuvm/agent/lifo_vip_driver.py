from cocotb.triggers import RisingEdge, FallingEdge, ReadOnly
from pyuvm import ConfigDB, uvm_driver
from ..common import LifoOp


async def drive_item(cfg, item):
    d = cfg.dut
    assert item.op in LifoOp
    await FallingEdge(d.clk)
    d.wr_en.value = int(item.op in (LifoOp.PUSH, LifoOp.BYPASS))
    d.rd_en.value = int(item.op in (LifoOp.POP, LifoOp.BYPASS))
    d.data_wr.value = item.data & ((1 << cfg.DATA_WIDTH) - 1)
    await RisingEdge(d.clk)
    item.full, item.empty = bool(d.lifo_full.value), bool(d.lifo_empty.value)
    item.success = not int(d.rst.value) and (item.op == LifoOp.BYPASS or
                    (item.op == LifoOp.PUSH and not item.full) or
                    (item.op == LifoOp.POP and not item.empty))
    await ReadOnly()
    item.read_data = int(d.data_rd.value)
    await FallingEdge(d.clk)
    d.wr_en.value = d.rd_en.value = 0


class LifoVipDriver(uvm_driver):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "lifo_vip_cfg")

    async def run_phase(self):
        while True:
            item = await self.seq_item_port.get_next_item()
            await drive_item(self.cfg, item)
            self.seq_item_port.item_done()
