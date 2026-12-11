from cocotb.triggers import RisingEdge, ReadOnly
from pyuvm import ConfigDB, uvm_monitor, uvm_analysis_port


class ListVipMonitor(uvm_monitor):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "list_vip_cfg")
        self.ap = uvm_analysis_port("ap", self)

    async def run_phase(self):
        d = self.cfg.dut
        while True:
            await RisingEdge(d.clk)
            pre = {name: int(getattr(d, name).value) for name in
                   ("rst", "op_en", "op_sel", "index_in", "data_in", "op_done", "op_in_progress")}
            await ReadOnly()
            post = {name: int(getattr(d, name).value) for name in
                    ("op_done", "op_in_progress", "op_error", "data_out", "len")}
            self.ap.write((pre, post))
