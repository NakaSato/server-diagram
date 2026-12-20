// Logical diagrams: hosts and services, the networks or zones they live in,
// and the connections between them. Built on fletcher.
//
// Usage:
//   #import "@preview/server-diagram:0.1.0": logical
//   #logical.diagram(
//     logical.host((0, 0), "web-01", id: <web>, ip: "10.0.1.10"),
//     logical.host((1, 0), "db-01", id: <db>, kind: "database"),
//     logical.link(<web>, <db>, label: "5432/tcp"),
//     logical.zone("App VLAN 10", <web>, <db>),
//   )

#import "@preview/fletcher:0.6.0" as fletcher
#import "icons.typ"

/// The raw fletcher `node` and `edge`, for anything the helpers below do not
/// cover. They can be mixed freely with `host`, `link` and `zone`.
#let node = fletcher.node
#let edge = fletcher.edge

/// Shape and color for each host kind.
#let kinds = (
  server: (shape: "rect", fill: rgb("#dbeafe"), label: "Server"),
  vm: (shape: "rect", fill: rgb("#e0f2fe"), label: "Virtual machine"),
  container: (shape: "rect", fill: rgb("#ccfbf1"), label: "Container"),
  service: (shape: "pill", fill: rgb("#ede9fe"), label: "Service"),
  database: (shape: "cylinder", fill: rgb("#dcfce7"), label: "Database"),
  storage: (shape: "cylinder", fill: rgb("#d9f99d"), label: "Storage"),
  load-balancer: (shape: "hexagon", fill: rgb("#fef3c7"), label: "Load balancer"),
  firewall: (shape: "octagon", fill: rgb("#fecaca"), label: "Firewall"),
  router: (shape: "circle", fill: rgb("#fde68a"), label: "Router"),
  switch: (shape: "rect", fill: rgb("#fef9c3"), label: "Switch"),
  internet: (shape: "ellipse", fill: rgb("#f1f5f9"), label: "Internet"),
  client: (shape: "pill", fill: rgb("#f5f5f4"), label: "Client"),
)

/// Line style and arrow heads for each link kind.
#let link-kinds = (
  data: (stroke: 0.7pt + luma(30), marks: "-|>"),
  both: (stroke: 0.7pt + luma(30), marks: "<|-|>"),
  network: (stroke: 0.9pt + luma(30), marks: "-"),
  vpn: (stroke: (paint: rgb("#7c3aed"), thickness: 0.8pt, dash: "dashed"), marks: "<|-|>"),
  replication: (stroke: (paint: rgb("#15803d"), thickness: 0.8pt, dash: "dotted"), marks: "-|>"),
  management: (stroke: (paint: luma(120), thickness: 0.6pt, dash: "dashed"), marks: "-"),
)

/// Color and border for each zone kind.
#let zone-kinds = (
  network: (fill: rgb("#eff6ff"), stroke: rgb("#3b82f6")),
  dmz: (fill: rgb("#fff7ed"), stroke: rgb("#f97316")),
  private: (fill: rgb("#f0fdf4"), stroke: rgb("#22c55e")),
  public: (fill: rgb("#fef2f2"), stroke: rgb("#ef4444")),
  management: (fill: rgb("#f8fafc"), stroke: rgb("#64748b")),
  cloud: (fill: rgb("#f5f3ff"), stroke: rgb("#8b5cf6")),
)

#let _lookup(table, kind, what) = {
  assert(
    kind in table,
    message: "server-diagram: unknown " + what + " " + repr(kind) + ". Use one of: " + table.keys().join(", "),
  )
  table.at(kind)
}

/// A diagram. Takes `host`, `link`, `zone` (and raw `node`/`edge`) calls;
/// any other named argument goes to `fletcher.diagram`.
/// -> content
#let diagram(..args) = fletcher.diagram(
  spacing: (4em, 3em),
  ..args,
)

/// A host, service or other endpoint.
///
/// - pos (array): Grid position `(x, y)`; y grows downward.
/// - name (str, content): Main label.
/// - id (label, none): Name to refer to it from `link` and `zone`, e.g. `<web>`.
/// - kind (str): One of the keys of `kinds`; sets shape and color.
/// - ip (str, content, none): Address, shown in monospace.
/// - details (str, content, none): Extra line, e.g. OS or software.
/// - icon (str, content, none): A bundled icon name such as
///   `"servers/Database_Server"`, or any content such as `image("x.svg")`.
///   Shown above the name.
/// - icon-size (length): Height of the icon.
/// - fill (color, auto): Overrides the kind's color.
/// - ..args: Passed to `fletcher.node`.
/// -> content
#let host(
  pos,
  name,
  id: none,
  kind: "server",
  ip: none,
  details: none,
  icon: none,
  icon-size: 2.2em,
  fill: auto,
  ..args,
) = {
  let style = _lookup(kinds, kind, "host kind")
  let fill = if fill == auto { style.fill } else { fill }
  let body = {
    set align(center)
    set par(leading: 0.35em)
    if icon != none {
      block(spacing: 0pt, below: 4pt, icons.resolve(icon, icon-size))
    }
    strong(name)
    if ip != none {
      linebreak()
      text(size: 0.75em, raw(if type(ip) == str { ip } else { ip.text }))
    }
    if details != none {
      linebreak()
      text(size: 0.7em, fill: luma(80), details)
    }
  }
  let extra = if style.shape == "rect" { (corner-radius: 3pt) } else { (:) }
  fletcher.node(
    pos,
    body,
    name: id,
    shape: style.shape,
    fill: fill,
    stroke: 0.6pt + fill.darken(50%),
    inset: 7pt,
    ..extra,
    ..args,
  )
}

/// A connection between two hosts.
///
/// - from (label, array): Start: a host id or a position.
/// - to (label, array): End: a host id or a position.
/// - label (str, content, none): Text on the line, e.g. a port.
/// - kind (str): One of the keys of `link-kinds`; sets line style and arrows.
/// - marks (str, auto): Overrides the kind's arrow heads, e.g. `"->"`.
/// - ..args: Passed to `fletcher.edge`, e.g. `bend: 20deg`.
/// -> content
#let link(from, to, label: none, kind: "data", marks: auto, ..args) = {
  let style = _lookup(link-kinds, kind, "link kind")
  fletcher.edge(
    from,
    to,
    marks: if marks == auto { style.marks } else { marks },
    stroke: style.stroke,
    ..if label != none { (label: text(size: 0.75em, label), label-fill: white) },
    ..args,
  )
}

/// A box drawn around hosts: a network, VLAN, subnet, cloud region…
/// Must come after the hosts it encloses. Zones can enclose other zones.
///
/// - name (str, content): Label shown in the top-left corner.
/// - ..members (label, array): Host ids or positions to enclose.
/// - id (label, none): Name for this zone, to put it inside another zone.
/// - kind (str): One of the keys of `zone-kinds`; sets the colors.
/// - subnet (str, none): Optional address range shown after the name.
/// - padding (length): Space between the members and the border.
/// - fill (color, auto), stroke (color, auto): Override the kind's colors.
/// - layer (int): Drawing layer; give an outer zone a lower one than the
///   zones inside it so it does not cover them.
/// -> content
#let zone(
  name,
  ..members,
  id: none,
  kind: "network",
  subnet: none,
  padding: 18pt,
  fill: auto,
  stroke: auto,
  layer: -2,
) = {
  let style = _lookup(zone-kinds, kind, "zone kind")
  let paint = if stroke == auto { style.stroke } else { stroke }
  let title = text(size: 0.7em, fill: paint.darken(30%), {
    strong(name)
    if subnet != none { [ #h(0.3em) #raw(subnet)] }
  })
  fletcher.node(
    enclose: members.pos(),
    name: id,
    inset: padding,
    snap: false,
    fill: if fill == auto { style.fill } else { fill },
    stroke: (paint: paint, thickness: 0.7pt, dash: "dashed"),
    corner-radius: 5pt,
    layer: layer,
    // fletcher places the body inside the inset; nudge it into the corner.
    align(top + left, move(dx: -padding + 5pt, dy: -padding + 4pt, title)),
  )
}

/// A legend of host kinds and link kinds.
///
/// - hosts (array, auto): Host kinds to show; `auto` shows all.
/// - links (array, auto): Link kinds to show; `auto` shows all.
/// -> content
#let legend(hosts: auto, links: auto) = {
  let hosts = if hosts == auto { kinds.keys() } else { hosts }
  let links = if links == auto { link-kinds.keys() } else { links }
  set text(size: 0.8em)
  let cells = hosts.map(k => {
    let s = _lookup(kinds, k, "host kind")
    (box(width: 10pt, height: 8pt, fill: s.fill, stroke: 0.5pt + s.fill.darken(50%)), s.label)
  })
  cells += links.map(k => {
    let s = _lookup(link-kinds, k, "link kind")
    (box(height: 8pt, align(horizon, line(length: 18pt, stroke: s.stroke))), upper(k.first()) + k.slice(1))
  })
  grid(
    columns: 8,
    column-gutter: (4pt, 12pt) * 4,
    row-gutter: 5pt,
    align: horizon,
    ..cells.flatten(),
  )
}
