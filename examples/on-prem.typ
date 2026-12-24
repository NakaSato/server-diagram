// An on-premises Windows domain with Active Directory and SQL Server.
// The devices are described once in on-prem.yaml; the network view, the
// racks and the table below are all drawn from it.
//
//   typst compile --root . examples/on-prem.typ

#import "../src/lib.typ": inventory as inv

#set page(width: auto, height: auto, margin: 1.5em)
#set text(size: 10pt)

#let infra = inv.inventory(..yaml("on-prem.yaml"))

= corp.local: network
#inv.logical-view(infra, spacing: (4em, 2.4em))

#pagebreak()
= corp.local: racks
#inv.physical-view(infra)

#pagebreak()
= corp.local: inventory
#inv.table(infra)
