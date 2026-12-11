from pyuvm import ConfigDB, uvm_agent
from .fifo_vip_driver import FifoVipDriver
from .fifo_vip_monitor import FifoVipMonitor
from .fifo_vip_sequencer import FifoVipSequencer
from ..common.fifo_vip_types import FifoAgentMode


class FifoVipAgent(uvm_agent):
    def __init__(self, name, parent, agent_type="WR"):
        super().__init__(name, parent)
        self.agent_type = agent_type

    def build_phase(self):
        cfg = ConfigDB().get(self, "", "fifo_vip_cfg")
        mode = cfg.wr_agent_mode if self.agent_type == "WR" else cfg.rd_agent_mode
        assert mode in (FifoAgentMode.MASTER, FifoAgentMode.MONITOR_ONLY)
        self.monitor = FifoVipMonitor("monitor", self, self.agent_type)
        self.ap = self.monitor.ap
        self.driver = self.sequencer = None
        if mode == FifoAgentMode.MASTER:
            self.driver = FifoVipDriver("driver", self, self.agent_type)
            self.sequencer = FifoVipSequencer("sequencer", self)

    def connect_phase(self):
        if self.driver is not None:
            self.driver.seq_item_port.connect(self.sequencer.seq_item_export)
