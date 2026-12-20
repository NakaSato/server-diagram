# server-diagram

A [Typst](https://typst.app) package for drawing server and infrastructure diagrams.

> Work in progress: the API is not stable yet.

## Usage

The package has two kinds of diagram and a set of icons:

- `physical`: rack elevations, showing which device sits in which unit.
- `logical`: hosts and services, the networks they belong to, and how they connect.
- `icons`: icons from [icons.diagrams.net](https://icons.diagrams.net).

### Physical: racks

```typst
#import "@preview/server-diagram:0.1.0": physical

#physical.rack-row(
  physical.rack("R01", units: 16, caption: [DC1 · Row A],
    physical.device(1, "ups-01", height: 2, kind: "ups", model: "SRT3000"),
    physical.device(7, "web-01", model: "R650"),
    physical.device(9, "db-01", height: 2, icon: "servers/Database_Server"),
    physical.device(15, "sw-01", kind: "switch", model: "C9300-48"),
    physical.device(16, "pp-01", kind: "patch-panel"),
  ),
  physical.rack("R02", units: 12, numbering: "top-down",
    physical.device(2, "sw-02", kind: "switch"),
  ),
)
#physical.legend()
```

`device(at, name, height: 1, kind: "server", model: none, icon: none, fill: auto)`:
`at` is the lowest unit the device uses. A device that overlaps another one or
sticks out of the rack stops compilation with an error.
Kinds: `server`, `storage`, `switch`, `router`, `firewall`, `patch-panel`, `kvm`, `ups`, `blank`, `other`.

### Logical: hosts, links and zones

```typst
#import "@preview/server-diagram:0.1.0": logical

#logical.diagram(
  logical.host((1, 0), "Internet", id: <net>, kind: "internet"),
  logical.host((1, 1), "lb-01", id: <lb>, kind: "load-balancer", ip: "10.0.1.5"),
  logical.host((0, 2), "web-01", id: <web>, ip: "10.0.1.11", icon: "servers/Generic_Server"),
  logical.host((2, 2), "db-01", id: <db>, kind: "database", ip: "10.0.2.21"),
  logical.link(<net>, <lb>, label: "443/tcp"),
  logical.link(<lb>, <web>),
  logical.link(<web>, <db>, label: "5432"),
  logical.zone("DMZ", <lb>, <web>, kind: "dmz", subnet: "10.0.1.0/24"),
  logical.zone("Data", <db>, kind: "private", subnet: "10.0.2.0/24"),
)
```

- `host(pos, name, id:, kind:, ip:, details:, icon:)`: `pos` is a grid cell `(x, y)`.
  Kinds: `server`, `vm`, `container`, `service`, `database`, `storage`,
  `load-balancer`, `firewall`, `router`, `internet`, `client`.
- `link(from, to, label:, kind:)`. Kinds: `data`, `both`, `network`, `vpn`, `replication`, `management`.
- `zone(name, ..members, kind:, subnet:)` must come after its members.
  Kinds: `network`, `dmz`, `private`, `public`, `management`, `cloud`.
- `logical.node` and `logical.edge` are fletcher's own, for anything else.

### Inventory: one description, every view

Describe each device once: where it sits in a rack, and where it sits in the network.
Then draw the rack view, the network view and a table from the same data, so they never disagree.
The data can live in a YAML, JSON or TOML file:

```yaml
# infra.yaml
racks:
  R01: { units: 16, caption: "DC1 · Row A" }
zones:
  dmz: { name: DMZ, kind: dmz, subnet: 10.0.1.0/24 }
devices:
  - { name: fw-01, kind: firewall, ip: 203.0.113.1, rack: R01, at: 14, pos: [1, 0] }
  - { name: web-01, ip: 10.0.1.11, model: R650, rack: R01, at: 7, zone: dmz, pos: [0, 1] }
  - { name: sw-01, kind: switch, rack: R01, at: 15 }   # rack only: no pos
links:
  - { from: fw-01, to: web-01, label: 443/tcp }
```

```typst
#import "@preview/server-diagram:0.1.0": inventory as inv

#let infra = inv.inventory(..yaml("infra.yaml"))
#inv.physical-view(infra)   // racks: devices with `rack` and `at`
#inv.logical-view(infra)    // network: devices with `pos`, their zones and links
#inv.table(infra)           // name, kind, IP, location, zone, model
```

Or write it in Typst with `inv.item("web-01", ip: .., rack: "R01", at: 7, pos: (0, 1))`
and `inv.connect("fw-01", "web-01", label: "443/tcp")`.

- A device can use any kind from either view. Kinds that exist on one side only are drawn as
  the closest kind on the other: a `database` is a `server` in the rack, and a `switch` is a host in the network.
  Set `hardware:` to choose the rack kind yourself.
- Zones can sit inside other zones with `parent: <zone key>`.
- Racks not listed under `racks` get 42 units.
- Mistakes such as a duplicate name, a link to an unknown device, an unknown zone,
  or two devices in the same unit stop compilation with a message saying what is wrong.

### Icons

`icon:` takes the name of a bundled icon, or any content such as `image("my.svg")`.

```typst
#import "@preview/server-diagram:0.1.0": icons
#icons.icon("kubernetes/pod", height: 2em)
#icons.sets.keys() // ("servers", "kubernetes")
```

Bundled sets (see [`src/icons/README.md`](src/icons/README.md) for licenses):
`servers/…` ([Servers](https://icons.diagrams.net/sets/servers), MIT) and
`kubernetes/…` ([Kubernetes](https://icons.diagrams.net/sets/kubernetes), Apache 2.0 / CC BY 4.0).

#### More icons: icons.diagrams.net, Azure, any draw.io library

[icons.diagrams.net](https://icons.diagrams.net) has about 95,000 icons in 1,081 sets
(Cisco, Fortinet, Arista, IBM, SAP, Kubernetes…). Each set has its own license, so they are
not bundled: import the ones you need into your own project (Python 3, no extra packages).

```sh
just icon-sets                         # list every set: name, icon count, title
just icon-sets cisco                   # only sets matching "cisco"
just get-icons my-project/icons kubernetes fortinet-products networking-icons-1
just get-icons my-project/icons all    # every set (large, slow)
just import-azure my-project/azure-icons        # Azure architecture icons
just import-azure my-project/azure-icons true   # plus Microsoft 365
just import-icons my-project/icons some-library.xml   # any draw.io library file or URL
```

Each run adds to the folder and rewrites its `index.typ`. Use the icons like this:

```typst
#import "icons/index.typ" as ext
#logical.host((0, 0), "fw-01", kind: "firewall", icon: ext.icon("fortinet-products/FortiGate-Base-Dark"))
#ext.names // every imported icon
```

The import writes `LICENSES.md` with the author and license of each set. Check it before
you publish a document: some sets are MIT or Apache, some only "free to use", and
Microsoft's Azure icons may be used in diagrams but not redistributed.
The Azure icons come from [dwarfered/azure-architecture-icons-for-drawio](https://github.com/dwarfered/azure-architecture-icons-for-drawio).

## Development

Requires [typst](https://github.com/typst/typst) and [just](https://github.com/casey/just);
[typstyle](https://github.com/typstyle-rs/typstyle) and [typos](https://github.com/crate-ci/typos) for the style check.

```sh
just test          # compile every file in tests/
just icon-sets     # list icon sets on icons.diagrams.net
just get-icons     # import icon sets (see above)
just check-style   # typos + typstyle
just setup         # install the pre-commit hook
```

To try the package locally under its `@preview` name before it is published:

```sh
just install-local
```

## License

MIT for the code. Bundled icons keep their own licenses: see `src/icons/README.md`.
