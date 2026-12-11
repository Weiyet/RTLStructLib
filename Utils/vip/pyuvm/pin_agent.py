"""Clocked pin transactions for the single-clock VIPs."""
import os
import random
import cocotb
from cocotb.triggers import Timer, RisingEdge, Edge, ReadOnly, with_timeout
from pyuvm import (ConfigDB, uvm_agent, uvm_driver, uvm_env, uvm_monitor,
                   uvm_root, uvm_sequence, uvm_sequence_item, uvm_sequencer,
                   uvm_analysis_port, uvm_subscriber, uvm_test)


class PinItem(uvm_sequence_item):
    def __init__(self, pins):
        super().__init__("request")
        self.pins = pins


class PinSequence(uvm_sequence):
    async def body(self):
        for pins in self.requests:
            item = PinItem(pins)
            await self.start_item(item)
            await self.finish_item(item)


class Driver(uvm_driver):
    async def run_phase(self):
        cfg = ConfigDB().get(self, "", "pin_cfg")
        while True:
            item = await self.seq_item_port.get_next_item()
            if isinstance(item, PinItem):
                await cfg.drive(item.pins)
            else:
                pins = cfg.item_pins(item)
                response = await cfg.drive(pins)
                cfg.update_item(item, response)
            self.seq_item_port.item_done()


class Monitor(uvm_monitor):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "pin_cfg")
        self.ap = uvm_analysis_port("ap", self)

    async def run_phase(self):
        cfg = self.cfg
        d = cfg.dut
        while True:
            await (Edge(d.clk) if cfg.both_edges else RisingEdge(d.clk))
            before = {k: int(getattr(d, k).value) for k in cfg.inputs}
            before["clk"] = int(d.clk.value)
            await ReadOnly()
            after = {k: int(getattr(d, k).value) for k in cfg.outputs}
            self.ap.write((before, after))


class Agent(uvm_agent):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "pin_cfg")
        self.monitor = self.cfg.monitor_type("monitor", self)
        self.driver = self.sequencer = None
        if self.cfg.active:
            self.driver = self.cfg.driver_type("driver", self)
            self.sequencer = uvm_sequencer("sequencer", self)

    def connect_phase(self):
        if self.driver is not None:
            self.driver.seq_item_port.connect(self.sequencer.seq_item_export)


class Environment(uvm_env):
    def build_phase(self):
        cfg = ConfigDB().get(self, "", "pin_cfg")
        self.agent = cfg.agent_type("agent", self)
        self.scoreboard = cfg.scoreboard_type("scoreboard", self)

    def get_sequencer(self):
        return self.agent.sequencer

    def connect_phase(self):
        self.agent.monitor.ap.connect(self.scoreboard.analysis_export)


class Scoreboard(uvm_subscriber):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "pin_cfg")
        self.checked = 0
        self.pending = None
        self.reset_seen = False

    def check_phase(self):
        assert self.reset_seen and self.checked, "No verified transactions"
        assert self.pending is None, "Unfinished request"


class Interface:
    both_edges = False
    start_pin = None
    reset_pin = "rst"
    reset_level = 1

    def __init__(self, dut, active):
        self.dut = dut
        self.active = active
        self.rng = random.Random(int(os.getenv("TB_SEED", "123")))
        self.limit = int(os.getenv("TB_TIMEOUT_CYCLES") or 1000)

    async def cycle(self):
        await Timer(3, units="ns")
        self.dut.clk.value = 1
        await Timer(4, units="ns")
        self.dut.clk.value = 0
        await Timer(3, units="ns")

    async def drive(self, pins):
        for k in self.inputs:
            getattr(self.dut, k).value = pins.get(k, 1-self.reset_level if k == self.reset_pin else 0)
        await self.cycle()
        if self.start_pin and pins.get(self.start_pin):
            getattr(self.dut, self.start_pin).value = 0
            for _ in range(self.limit):
                if int(self.dut.op_done.value):
                    break
                await self.cycle()
            else:
                raise AssertionError("Operation timed out")
            response = {k: int(getattr(self.dut, k).value) for k in self.outputs}
            await self.cycle()
            return response
        return {k: int(getattr(self.dut, k).value) for k in self.outputs}


class PinTest(uvm_test):
    def build_phase(self):
        self.cfg = ConfigDB().get(self, "", "pin_cfg")
        self.env = self.cfg.env_type("env", self)

    async def run_phase(self):
        self.raise_objection()
        cfg = self.cfg
        requests = cfg.requests()
        if cfg.active:
            seq = PinSequence("sequence")
            seq.requests = requests
            await seq.start(self.env.agent.sequencer)
            for sequence_type in cfg.sequence_types:
                sequence = sequence_type("legacy_sequence")
                sequence.cfg = cfg
                await sequence.start(self.env.agent.sequencer)
        else:
            assert self.env.agent.driver is None
            for pins in requests:
                await cfg.drive(pins)
        self.drop_objection()


async def run(cfg):
    for k in cfg.inputs:
        getattr(cfg.dut, k).value = cfg.reset_level if k == cfg.reset_pin else 0
    cfg.dut.clk.value = 0
    await Timer(1, units="ns")  # Settle initial pins before arming edge monitors.
    ConfigDB().set(None, "*", "pin_cfg", cfg)
    ConfigDB().set(None, "*", cfg.config_key, cfg)
    await with_timeout(uvm_root().run_test(PinTest, keep_singletons=True), 2, "ms")
