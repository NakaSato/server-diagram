#import "../src/lib.typ": physical

#set page(width: auto, height: auto, margin: 1em)

#let d = physical.device(3, "web-01", height: 2, model: "R650")
#assert.eq(d.height, 2)
#assert.eq(d.kind, "server")

#physical.rack-row(
  physical.rack(
    "R01",
    units: 16,
    caption: [DC1 · Row A],
    physical.device(1, "ups-01", height: 2, kind: "ups", model: "SRT3000"),
    physical.device(4, "nas-01", height: 2, kind: "storage", model: "TS-873"),
    physical.device(7, "web-01", model: "R650"),
    physical.device(8, "web-02", model: "R650"),
    physical.device(9, "db-01", height: 2, model: "R750", icon: "servers/Database_Server"),
    physical.device(12, "kvm-01", kind: "kvm"),
    physical.device(14, "fw-01", kind: "firewall", model: "FG-100F"),
    physical.device(15, "sw-01", kind: "switch", model: "C9300-48"),
    physical.device(16, "pp-01", kind: "patch-panel", model: "Cat6 24p"),
  ),
  physical.rack(
    "R02",
    units: 12,
    numbering: "top-down",
    physical.device(1, "pp-02", kind: "patch-panel"),
    physical.device(2, "sw-02", kind: "switch"),
    physical.device(4, "backup-01", height: 3, kind: "storage", icon: "servers/Generic_Server"),
    physical.device(11, "pdu-01", height: 2, kind: "ups"),
  ),
)

#v(1em)
#physical.legend()
