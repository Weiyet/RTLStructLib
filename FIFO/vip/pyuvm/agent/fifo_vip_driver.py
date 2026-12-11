"""Drive one enable pulse per item, away from the sampling edge."""
from cocotb.triggers import RisingEdge, FallingEdge, ReadOnly
from pyuvm import ConfigDB, uvm_driver
from ..common.fifo_vip_types import FifoOp


async def drive_item(cfg, side, item):
    dut = cfg.dut
    clock = dut.wr_clk if side == "WR" else dut.rd_clk
    enable = dut.wr_en if side == "WR" else dut.rd_en
    expected_op = FifoOp.WRITE if side == "WR" else FifoOp.READ
    assert item.op in (expected_op, FifoOp.IDLE), "Operation sent to wrong FIFO port"
    await FallingEdge(clock)
    enable.value = int(item.op != FifoOp.IDLE)
    if side == "WR":
        dut.data_wr.value = item.data & ((1 << cfg.DATA_WIDTH) - 1)
    await RisingEdge(clock)
    flag = dut.fifo_full if side == "WR" else dut.fifo_empty
    item.full = bool(dut.fifo_full.value)
    item.empty = bool(dut.fifo_empty.value)
    item.success = item.op != FifoOp.IDLE and not int(flag.value) and not int(dut.rst.value)
    if side == "RD":
        item.read_data = int(dut.data_rd.value)
        if cfg.RD_BUFFER:
            await ReadOnly()
            item.read_data = int(dut.data_rd.value)
    await FallingEdge(clock)
    enable.value = 0


class FifoVipDriver(uvm_driver):
    def __init__(self, name, parent, driver_type="WR"):
        super().__init__(name, parent)
        self.driver_type = driver_type

    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "fifo_vip_cfg")

    async def run_phase(self):
        while True:
            item = await self.seq_item_port.get_next_item()
            await drive_item(self.cfg, self.driver_type, item)
            self.seq_item_port.item_done()
