#import "../src/lib.typ": inventory as inv

#set page(width: auto, height: auto, margin: 1em)

// From a data file.
#let infra = inv.inventory(..yaml("data/infra.yaml"))
#assert.eq(infra.devices.len(), 11)
#assert.eq(infra.racks.keys(), ("R01", "R02"))

#inv.physical-view(infra)
#pagebreak()
#inv.logical-view(infra)
#pagebreak()
#inv.table(infra)
#pagebreak()

// From Typst, with a rack that is not declared (gets 42U by default).
#let small = inv.inventory(
  devices: (
    inv.item("esx-01", rack: "R9", at: 10, height: 2, pos: (0, 0)),
    inv.item("vm-app", kind: "vm", pos: (1, 0)),
  ),
  links: (inv.connect("esx-01", "vm-app", kind: "management"),),
)
#assert.eq(small.racks.at("R9"), (:))
#inv.logical-view(small, legend: false)

// Extra keys on a link (as from YAML) go to `logical.link`; a number for `bend` is in degrees.
#let extra = inv.inventory(
  devices: ((name: "a", pos: (0, 0)), (name: "b", pos: (1, 0))),
  links: ((from: "a", to: "b", marks: "<|-|>", bend: 20),),
)
#assert.eq(extra.links.first().args, (marks: "<|-|>", bend: 20deg))
#inv.logical-view(extra, legend: false)
