"""Capture request pins before the edge and result pins after RTL updates."""
from cocotb.triggers import RisingEdge, ReadOnly
from pyuvm import ConfigDB, uvm_monitor, uvm_analysis_port


class LifoVipMonitor(uvm_monitor):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "lifo_vip_cfg")
        self.ap = uvm_analysis_port("ap", self)

    async def run_phase(self):
        d = self.cfg.dut
        cycles = 0
        while True:
            await RisingEdge(d.clk)
            pre = {name: int(getattr(d, name).value) for name in ("rst", "wr_en", "rd_en", "data_wr")}
            await ReadOnly()
            post = {name: int(getattr(d, name).value) for name in ("lifo_full", "lifo_empty", "data_rd")}
            self.ap.write((pre, post))
            cycles += 1
            assert cycles <= self.cfg.timeout_cycles, "LIFO VIP watchdog expired"
