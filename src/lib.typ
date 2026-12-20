// Entrypoint of the `server-diagram` package.
// Everything defined (or re-exported) here is public API.
//
// - `physical`: rack elevations (where hardware sits).
// - `logical`: hosts, services, zones and the links between them.
// - `icons`: icons bundled from icons.diagrams.net.
// - `inventory`: describe devices once, draw both views and a table.

#import "physical.typ"
#import "logical.typ"
#import "icons.typ"
#import "inventory.typ"

/// A single server node.
///
/// - name (str, content): Label shown inside the node.
/// - kind (str, content, none): Optional subtitle, e.g. "database".
/// - fill (color): Background color of the node.
/// -> content
#let server(name, kind: none, fill: blue.lighten(85%)) = box(
  fill: fill,
  stroke: 0.6pt + fill.darken(50%),
  radius: 3pt,
  inset: (x: 8pt, y: 6pt),
  align(center, {
    strong(name)
    if kind != none {
      linebreak()
      text(size: 0.8em, kind)
    }
  }),
)
