from cocotb.triggers import RisingEdge, FallingEdge, ReadOnly, Timer
from pyuvm import ConfigDB, uvm_driver
from ..common.list_vip_types import ListOp


async def reset_dut(cfg):
    d = cfg.dut
    await FallingEdge(d.clk)
    await Timer(1, units="ns")
    d.op_en.value = 0
    d.rst.value = 1
    await Timer(1, units="ns")
    assert all(int(getattr(d, name).value) == 0 for name in
               ("len", "data_out", "op_done", "op_error", "op_in_progress")), "List reset mismatch"
    for _ in range(3):
        await FallingEdge(d.clk)
    d.rst.value = 0
    await FallingEdge(d.clk)


async def drive_item(cfg, item):
    d = cfg.dut
    assert not int(d.op_done.value) and not int(d.op_in_progress.value), "List not idle"
    await FallingEdge(d.clk)
    d.op_en.value = int(item.op != ListOp.IDLE)
    d.op_sel.value = item.op.value & 7
    d.index_in.value = item.index & cfg.index_mask
    d.data_in.value = item.data & cfg.data_mask
    item.matches = []
    if item.op == ListOp.IDLE:
        await FallingEdge(d.clk)
        return
    for cycle in range(cfg.timeout_cycles):
        await RisingEdge(d.clk)
        await ReadOnly()
        done, busy = int(d.op_done.value), int(d.op_in_progress.value)
        if done and busy:
            item.matches.append(int(d.data_out.value))
        if item.abort and cycle == 0:
            assert busy, "Reset-abort scenario requires a multicycle command"
            await reset_dut(cfg)
            return
        if done and not busy:
            item.result_data = int(d.data_out.value)
            item.op_error = bool(d.op_error.value)
            item.op_done, item.op_in_progress = True, False
            item.current_len = int(d.len.value)
            break
        await FallingEdge(d.clk)
        d.op_en.value = int(item.disturb and busy)
        d.op_sel.value = ListOp.INSERT.value
        d.index_in.value = cfg.index_mask
        d.data_in.value = (item.data ^ cfg.data_mask) & cfg.data_mask
    else:
        raise AssertionError("List VIP operation timed out")
    await FallingEdge(d.clk)
    d.op_en.value = 0
    await RisingEdge(d.clk)
    await ReadOnly()
    assert not int(d.op_done.value) and not int(d.op_in_progress.value), "List completion did not clear"
    await FallingEdge(d.clk)


class ListVipDriver(uvm_driver):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "list_vip_cfg")

    async def run_phase(self):
        while True:
            item = await self.seq_item_port.get_next_item()
            await drive_item(self.cfg, item)
            self.seq_item_port.item_done()
