#import "icons.typ"

// Physical diagrams: rack elevations showing where each device sits.
//
// Usage:
//   #import "@preview/server-diagram:0.1.0": physical
//   #physical.rack("R01", units: 12,
//     physical.device(1, "ups-01", height: 2, kind: "ups"),
//     physical.device(12, "sw-01", kind: "switch"),
//   )

/// Colors and labels for each device kind. Pass `fill:` to `device` to
/// override one device, or read this to build your own legend.
#let kinds = (
  server: (fill: rgb("#dbeafe"), label: "Server"),
  storage: (fill: rgb("#dcfce7"), label: "Storage"),
  switch: (fill: rgb("#fef3c7"), label: "Switch"),
  router: (fill: rgb("#fde68a"), label: "Router"),
  firewall: (fill: rgb("#fecaca"), label: "Firewall"),
  patch-panel: (fill: rgb("#e5e7eb"), label: "Patch panel"),
  kvm: (fill: rgb("#ede9fe"), label: "KVM"),
  ups: (fill: rgb("#fed7aa"), label: "UPS / PDU"),
  blank: (fill: rgb("#f3f4f6"), label: "Blank panel"),
  other: (fill: rgb("#f5f5f4"), label: "Other"),
)

#let _kind(kind) = {
  assert(
    kind in kinds,
    message: "server-diagram: unknown device kind "
      + repr(kind)
      + ". Use one of: "
      + kinds.keys().join(", "),
  )
  kinds.at(kind)
}

/// One device mounted in a rack.
///
/// - at (int): The lowest rack unit (U) the device occupies.
/// - name (str, content): Label shown on the device.
/// - height (int): How many units tall the device is.
/// - kind (str): One of the keys of `kinds`; sets the color.
/// - model (str, content, none): Optional model, shown on the right.
/// - icon (str, content, none): A bundled icon name or any content, such as
///   `image("x.svg")`, drawn at the left of the device.
/// - fill (color, auto): Overrides the kind's color.
/// -> dictionary
#let device(
  at,
  name,
  height: 1,
  kind: "server",
  model: none,
  icon: none,
  fill: auto,
) = {
  assert(type(at) == int and at >= 1, message: "server-diagram: device `at` must be an integer >= 1, got " + repr(at))
  assert(
    type(height) == int and height >= 1,
    message: "server-diagram: device height must be an integer >= 1, got " + repr(height),
  )
  let style = _kind(kind)
  (
    _type: "rack-device",
    at: at,
    name: name,
    height: height,
    kind: kind,
    model: model,
    icon: icon,
    fill: if fill == auto { style.fill } else { fill },
  )
}

#let _check(name, units, devices) = {
  let used = (:)
  for d in devices {
    assert(
      type(d) == dictionary and d.at("_type", default: none) == "rack-device",
      message: "server-diagram: rack " + repr(name) + " takes devices made with `device(..)`",
    )
    let top = d.at + d.height - 1
    assert(
      top <= units,
      message: "server-diagram: "
        + repr(d.name)
        + " reaches U"
        + str(top)
        + " but rack "
        + repr(name)
        + " has only "
        + str(units)
        + "U",
    )
    for u in range(d.at, top + 1) {
      let k = str(u)
      assert(
        k not in used,
        message: "server-diagram: " + repr(d.name) + " and " + repr(used.at(k, default: "")) + " both use U" + k,
      )
      used.insert(k, d.name)
    }
  }
}

/// A rack elevation: the front view of a rack with its devices.
///
/// - name (str, content): Rack name, shown above the rack.
/// - ..devices (dictionary): Devices made with `device(..)`.
/// - units (int): Rack height in units.
/// - unit-height (length): Drawn height of one unit.
/// - width (length): Drawn width of the mounting area.
/// - numbering (str): `"bottom-up"` (U1 at the bottom, the usual way)
///   or `"top-down"`.
/// - caption (str, content, none): Optional text below the rack, such as
///   its location.
/// -> content
#let rack(
  name,
  ..devices,
  units: 42,
  unit-height: 12pt,
  width: 160pt,
  numbering: "bottom-up",
  caption: none,
) = {
  assert(numbering in ("bottom-up", "top-down"), message: "server-diagram: numbering must be \"bottom-up\" or \"top-down\"")
  let devices = devices.pos()
  _check(name, units, devices)

  let frame = 0.8pt + luma(40)
  let rail = 10pt
  // Distance from the top of the mounting area to the top of unit `u`.
  let y-of(u, h) = if numbering == "bottom-up" {
    (units - (u + h - 1)) * unit-height
  } else { (u - 1) * unit-height }

  let numbers = box(width: rail, height: units * unit-height, {
    for u in range(1, units + 1) {
      place(top + center, dy: y-of(u, 1), box(
        height: unit-height,
        align(horizon, text(size: 5pt, fill: luma(110), str(u))),
      ))
    }
  })

  let bay = box(width: width, height: units * unit-height, fill: luma(250), {
    // Empty slots.
    for u in range(1, units + 1) {
      place(top + left, dy: y-of(u, 1), line(length: width, stroke: 0.3pt + luma(225)))
    }
    for d in devices {
      let h = d.height * unit-height
      place(top + left, dy: y-of(d.at, d.height), box(
        width: width,
        height: h,
        fill: d.fill,
        stroke: 0.6pt + d.fill.darken(45%),
        radius: 1pt,
        inset: (x: 5pt),
        {
          set text(size: calc.min(7pt, unit-height * 0.62))
          let icon = icons.resolve(d.icon, calc.min(h - 3pt, 3 * unit-height))
          align(horizon, grid(
            columns: (auto, 1fr, auto),
            column-gutter: (if icon == none { 0pt } else { 4pt }, 4pt),
            align: horizon,
            icon, strong(d.name), if d.model != none { text(fill: luma(70), d.model) },
          ))
        },
      ))
    }
  })

  align(center, stack(
    spacing: 4pt,
    text(weight: "bold", name),
    block(stroke: frame, fill: luma(70), inset: (x: 0pt, y: 6pt), radius: 2pt, grid(
      columns: 3,
      box(fill: luma(235), numbers), bay, box(fill: luma(235), numbers),
    )),
    if caption != none { text(size: 0.8em, fill: luma(90), caption) },
  ))
}

/// Racks side by side, bottoms aligned.
///
/// - ..racks (content): Racks made with `rack(..)`.
/// - gap (length): Space between racks.
/// -> content
#let rack-row(..racks, gap: 16pt) = grid(
  columns: racks.pos().len(),
  column-gutter: gap,
  align: bottom,
  ..racks.pos(),
)

/// A legend of device kinds.
///
/// - only (array, auto): Kinds to show; `auto` shows all of them.
/// -> content
#let legend(only: auto) = {
  let keys = if only == auto { kinds.keys() } else { only }
  set text(size: 0.8em)
  grid(
    columns: 2 * calc.min(keys.len(), 5),
    column-gutter: 4pt,
    row-gutter: 4pt,
    align: horizon,
    ..keys
      .map(k => {
        let s = _kind(k)
        (box(width: 10pt, height: 8pt, fill: s.fill, stroke: 0.5pt + s.fill.darken(45%)), [#s.label#h(8pt)])
      })
      .flatten()
  )
}
