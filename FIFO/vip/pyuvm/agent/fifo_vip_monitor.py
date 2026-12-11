"""Observe accepted transfers from DUT pins, independently of the driver."""
from cocotb.triggers import RisingEdge, ReadOnly
from pyuvm import ConfigDB, uvm_monitor, uvm_analysis_port


class FifoVipMonitor(uvm_monitor):
    def __init__(self, name, parent, monitor_type="WR"):
        super().__init__(name, parent)
        self.monitor_type = monitor_type
        self.ap = uvm_analysis_port("ap", self)

    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "fifo_vip_cfg")

    async def run_phase(self):
        d = self.cfg.dut
        write = self.monitor_type == "WR"
        clock = d.wr_clk if write else d.rd_clk
        cycles = 0
        while True:
            await RisingEdge(clock)
            reset = int(d.rst.value)
            enabled = int((d.wr_en if write else d.rd_en).value)
            blocked = int((d.fifo_full if write else d.fifo_empty).value)
            data = int(d.data_wr.value) if write else int(d.data_rd.value)
            await ReadOnly()
            if not write and self.cfg.RD_BUFFER:
                data = int(d.data_rd.value)
            self.ap.write(dict(reset=reset, enabled=enabled, blocked=blocked, data=data,
                               full=int(d.fifo_full.value), empty=int(d.fifo_empty.value)))
            cycles += 1
            assert cycles <= self.cfg.timeout_cycles, "FIFO VIP watchdog expired"
