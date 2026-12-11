from pyuvm import ConfigDB, uvm_agent
from .list_vip_driver import ListVipDriver
from .list_vip_monitor import ListVipMonitor
from .list_vip_sequencer import ListVipSequencer


class ListVipAgent(uvm_agent):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "list_vip_cfg")
        self.monitor = ListVipMonitor("monitor", self)
        self.driver = self.sequencer = None
        if self.cfg.is_active:
            self.driver = ListVipDriver("driver", self)
            self.sequencer = ListVipSequencer("sequencer", self)

    def connect_phase(self):
        if self.driver is not None:
            self.driver.seq_item_port.connect(self.sequencer.seq_item_export)
