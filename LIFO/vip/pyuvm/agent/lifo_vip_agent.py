from pyuvm import ConfigDB, uvm_agent
from .lifo_vip_driver import LifoVipDriver
from .lifo_vip_monitor import LifoVipMonitor
from .lifo_vip_sequencer import LifoVipSequencer


class LifoVipAgent(uvm_agent):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "lifo_vip_cfg")
        self.monitor = LifoVipMonitor("monitor", self)
        self.driver = self.sequencer = None
        if self.cfg.is_active:
            self.driver = LifoVipDriver("driver", self)
            self.sequencer = LifoVipSequencer("sequencer", self)

    def connect_phase(self):
        if self.driver is not None:
            self.driver.seq_item_port.connect(self.sequencer.seq_item_export)
