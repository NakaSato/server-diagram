// Icons bundled from icons.diagrams.net. See src/icons/README.md for the
// license of each set.
//
// Usage:
//   #icons.icon("servers/Database_Server")
//   #icons.icon("kubernetes/pod", height: 2em)
//   #logical.host((0, 0), "db-01", icon: "servers/PostgreSQL_Server")
//
// Any other icon from icons.diagrams.net: download its SVG into your own
// project and pass `image("my-icon.svg")` wherever `icon:` is accepted.

#import "icon-names.typ": names

/// Every bundled icon, by set: `(servers: ("AIMS", ...), kubernetes: (...))`.
#let sets = names

/// A bundled icon.
///
/// - name (str): `"<set>/<icon>"`, e.g. `"servers/Generic_Server"`.
/// - height (length, auto): Drawn height.
/// - width (length, auto): Drawn width.
/// -> content
#let icon(name, height: 1.5em, width: auto) = {
  let parts = name.split("/")
  assert(
    parts.len() == 2 and parts.first() in names,
    message: "server-diagram: icon names look like \"<set>/<icon>\" with set one of: " + names.keys().join(", "),
  )
  let (group, file) = parts
  assert(
    file in names.at(group),
    message: "server-diagram: no icon " + repr(file) + " in set " + repr(group) + ". Available: " + names.at(group).join(", "),
  )
  image("icons/" + group + "/" + file + ".svg", height: height, width: width)
}

// Turn an `icon:` argument (none, a bundled name, or any content such as
// `image(..)`) into content of the given height.
#let resolve(value, height) = {
  if value == none { none } else if type(value) == str { icon(value, height: height) } else {
    box(height: height, value)
  }
}
