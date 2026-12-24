// Inventory: describe each device once, then draw the physical (rack) view,
// the logical (network) view and a table from the same data.
//
// Usage:
//   #import "@preview/server-diagram:0.1.0": inventory as inv
//   #let infra = inv.inventory(
//     racks: (R01: (units: 16),),
//     zones: (dmz: (name: "DMZ", kind: "dmz", subnet: "10.0.1.0/24"),),
//     devices: (
//       inv.item("web-01", ip: "10.0.1.11", rack: "R01", at: 7, zone: "dmz", pos: (0, 0)),
//       inv.item("sw-01", kind: "switch", rack: "R01", at: 16),
//     ),
//     links: (inv.connect("web-01", "sw-01", kind: "network"),),
//   )
//   #inv.physical-view(infra)
//   #inv.logical-view(infra)
//   #inv.table(infra)
//
// Devices, links, racks and zones are plain dictionaries, so the whole
// inventory can come from a data file:
//   #let infra = inv.inventory(..yaml("infra.yaml"))

#import "physical.typ"
#import "logical.typ"

// A device kind that exists only on one side is drawn as the closest kind
// on the other side; `none` means "not drawn there".
#let _to-physical = (
  database: "server",
  load-balancer: "server",
  vm: none,
  container: none,
  service: none,
  internet: none,
  client: none,
)
#let _to-logical = (
  patch-panel: none,
  kvm: none,
  ups: none,
  blank: none,
  other: "server",
)

#let _err(msg) = panic("server-diagram: " + msg)

/// One device. Every field except `name` is optional: give `rack` and `at`
/// to place it in a rack, and `pos` to place it in the logical view.
///
/// - name (str): Unique name, used to refer to it from links.
/// - kind (str): Any kind from `logical.kinds` or `physical.kinds`.
/// - ip (str, none), details (str, content, none), model (str, none),
///   icon (str, content, none): Shown on the device.
/// - rack (str, none), at (int, none), height (int): Position in a rack.
/// - zone (str, none): Key of a zone in `inventory(zones: ..)`.
/// - pos (array, none): Grid position `(x, y)` in the logical view.
/// - hardware (str, auto): Physical kind, when it differs from `kind`.
/// -> dictionary
#let item(
  name,
  kind: "server",
  ip: none,
  details: none,
  model: none,
  icon: none,
  rack: none,
  at: none,
  height: 1,
  zone: none,
  pos: none,
  hardware: auto,
) = (
  name: name,
  kind: kind,
  ip: ip,
  details: details,
  model: model,
  icon: icon,
  rack: rack,
  at: at,
  height: height,
  zone: zone,
  pos: pos,
  hardware: hardware,
)

/// A connection between two devices, by name.
/// - label (str, content, none), kind (str): See `logical.link`.
/// - ..args: Passed to `logical.link`, e.g. `bend: 20deg`.
/// -> dictionary
#let connect(from, to, label: none, kind: "data", ..args) = (
  from: from,
  to: to,
  label: label,
  kind: kind,
  args: args.named(),
)

#let _defaults = item("")

/// Checks and completes an inventory.
///
/// - devices (array): Devices made with `item(..)` or plain dictionaries.
/// - links (array): Links made with `connect(..)` or dictionaries. Extra keys
///   in a dictionary, such as `marks` or `bend` (a number is in degrees), go
///   to `logical.link`.
/// - racks (dictionary): Rack options by rack name: `units`, `caption`,
///   `numbering`, `unit-height`, `width`. Racks used by devices but not
///   listed here get 42 units.
/// - zones (dictionary): Zones by key: `name`, `kind`, `subnet`, `icon`,
///   `parent` (the key of a zone it sits in).
/// -> dictionary
#let inventory(devices: (), links: (), racks: (:), zones: (:)) = {
  let devices = devices.map(d => {
    if type(d) != dictionary or "name" not in d { _err("each device needs a `name`") }
    let d = _defaults + d
    if type(d.name) != str { _err("device names must be strings, got " + repr(d.name)) }
    if d.kind not in logical.kinds and d.kind not in physical.kinds {
      _err(
        "unknown kind "
          + repr(d.kind)
          + " for "
          + repr(d.name)
          + ". Use one of: "
          + (logical.kinds.keys() + physical.kinds.keys()).dedup().join(", "),
      )
    }
    if d.pos != none { d.pos = d.pos.map(float) }
    if (d.rack == none) != (d.at == none) { _err(repr(d.name) + " needs both `rack` and `at`, or neither") }
    if d.zone != none and d.zone not in zones { _err(repr(d.name) + " is in unknown zone " + repr(d.zone)) }
    d
  })

  let names = devices.map(d => d.name)
  for (i, n) in names.enumerate() {
    if n in names.slice(0, i) { _err("two devices are named " + repr(n)) }
  }

  let links = links.map(l => {
    let l = (label: none, kind: "data", args: (:)) + l
    // Other keys, e.g. `marks` or `bend` from a data file, go to `logical.link`.
    // YAML has no angles, so a number for `bend` is in degrees.
    for (key, value) in l {
      if key in ("from", "to", "label", "kind", "args") { continue }
      l.args.insert(key, if key == "bend" and type(value) in (int, float) { value * 1deg } else { value })
      let _ = l.remove(key)
    }
    for end in (l.from, l.to) {
      if end not in names { _err("link to unknown device " + repr(end)) }
    }
    l
  })

  for (key, z) in zones {
    if z.at("parent", default: none) not in (none, ..zones.keys()) {
      _err("zone " + repr(key) + " has unknown parent " + repr(z.parent))
    }
  }

  // Racks in the order given, then any others in the order devices use them.
  let racks = racks
  for d in devices {
    if d.rack != none and d.rack not in racks { racks.insert(d.rack, (:)) }
  }

  (_type: "inventory", devices: devices, links: links, racks: racks, zones: zones)
}

#let _check(infra) = {
  if type(infra) != dictionary or infra.at("_type", default: none) != "inventory" {
    _err("expected an inventory made with `inventory(..)`")
  }
}

#let _hardware(d) = {
  if d.hardware != auto { return d.hardware }
  if d.kind in physical.kinds { d.kind } else { _to-physical.at(d.kind, default: "server") }
}

/// The racks, with every device that has a `rack`.
///
/// - only (array, auto): Rack names to draw; `auto` draws all.
/// - legend (bool): Add a legend of the kinds used.
/// - gap (length): Space between racks.
/// -> content
#let physical-view(infra, only: auto, legend: true, gap: 16pt) = {
  _check(infra)
  let names = if only == auto { infra.racks.keys() } else { only }
  let used = ()
  let drawn = ()
  for r in names {
    if r not in infra.racks { _err("unknown rack " + repr(r)) }
    let devices = ()
    for d in infra.devices.filter(d => d.rack == r) {
      let hw = _hardware(d)
      if hw == none { _err(repr(d.name) + " (" + d.kind + ") is placed in a rack; give it a `hardware:` kind") }
      used.push(hw)
      devices.push(physical.device(d.at, d.name, height: d.height, kind: hw, model: d.model, icon: d.icon))
    }
    drawn.push(physical.rack(r, ..devices, ..infra.racks.at(r)))
  }
  physical.rack-row(..drawn, gap: gap)
  if legend and used.len() > 0 {
    v(8pt)
    physical.legend(only: physical.kinds.keys().filter(k => k in used))
  }
}

/// The network view: every device with a `pos`, its zone, and the links.
///
/// - legend (bool): Add a legend of the kinds used.
/// - ..args: Passed to `logical.diagram`, e.g. `spacing: (5em, 3em)`.
/// -> content
#let logical-view(infra, legend: true, ..args) = {
  _check(infra)
  let shown = infra.devices.filter(d => d.pos != none)
  let shown-names = shown.map(d => d.name)
  let kind-of(d) = if d.kind in logical.kinds { d.kind } else {
    let k = _to-logical.at(d.kind, default: "server")
    if k == none { "server" } else { k }
  }

  let hosts = shown.map(d => logical.host(
    d.pos,
    d.name,
    id: label(d.name),
    kind: kind-of(d),
    ip: d.ip,
    details: d.details,
    icon: d.icon,
  ))

  let links = infra
    .links
    .filter(l => l.from in shown-names and l.to in shown-names)
    .map(l => logical.link(label(l.from), label(l.to), label: l.label, kind: l.kind, ..l.args))

  // Inner zones first, so an outer zone can enclose them.
  let depth(key) = {
    let n = 0
    let z = infra.zones.at(key)
    while z.at("parent", default: none) != none {
      n += 1
      z = infra.zones.at(z.parent)
    }
    n
  }
  let zone-keys = infra.zones.keys().sorted(key: k => -depth(k))
  let zones = ()
  let drawn-zones = ()
  for key in zone-keys {
    let z = infra.zones.at(key)
    let members = shown.filter(d => d.zone == key).map(d => label(d.name))
    members += drawn-zones.filter(c => infra.zones.at(c).at("parent", default: none) == key).map(c => label("zone:" + c))
    if members.len() == 0 { continue }
    zones.push(logical.zone(
      z.at("name", default: key),
      ..members,
      id: label("zone:" + key),
      kind: z.at("kind", default: "network"),
      subnet: z.at("subnet", default: none),
      icon: z.at("icon", default: auto),
      // Outer zones below inner ones (fletcher draws zones at layer -2).
      layer: -2 - (zone-keys.len() - depth(key)),
      padding: if drawn-zones.any(c => infra.zones.at(c).at("parent", default: none) == key) { 26pt } else { auto },
    ))
    drawn-zones.push(key)
  }

  logical.diagram(..hosts, ..links, ..zones, ..args)
  if legend and shown.len() > 0 {
    v(8pt)
    let kinds = shown.map(kind-of).dedup()
    logical.legend(
      hosts: logical.kinds.keys().filter(k => k in kinds),
      links: logical.link-kinds.keys().filter(k => infra.links.any(l => l.kind == k)),
    )
  }
}

/// A table of every device: name, kind, IP, location, zone and model.
/// -> content
#let table(infra) = {
  _check(infra)
  let dash = text(fill: luma(150), [–])
  let or-dash(v) = if v == none { dash } else { v }
  set text(size: 0.85em)
  std.table(
    columns: 6,
    stroke: (x, y) => if y == 0 { (bottom: 0.7pt) } else { (bottom: 0.3pt + luma(220)) },
    inset: (x: 6pt, y: 4pt),
    std.table.header(..([Name], [Kind], [IP], [Location], [Zone], [Model]).map(strong)),
    ..infra
      .devices
      .map(d => (
        d.name,
        d.kind,
        if d.ip == none { dash } else { raw(d.ip) },
        if d.rack == none { dash } else {
          d.rack + " U" + str(d.at) + if d.height > 1 { "–" + str(d.at + d.height - 1) }
        },
        if d.zone == none { dash } else { infra.zones.at(d.zone).at("name", default: d.zone) },
        or-dash(d.model),
      ))
      .flatten()
  )
}
