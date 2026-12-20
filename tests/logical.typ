#import "../src/lib.typ": logical, icons

#set page(width: auto, height: auto, margin: 1em)

#logical.diagram(
  logical.host((1, 0), "Internet", id: <net>, kind: "internet"),
  logical.host((1, 1), "fw-01", id: <fw>, kind: "firewall", ip: "203.0.113.1"),
  logical.host((1, 2), "lb-01", id: <lb>, kind: "load-balancer", ip: "10.0.1.5"),
  logical.host((0, 3), "web-01", id: <web1>, ip: "10.0.1.11", details: "nginx", icon: "servers/Web_Service_IIS"),
  logical.host((2, 3), "web-02", id: <web2>, ip: "10.0.1.12", details: "nginx", icon: "servers/Generic_Server"),
  logical.host((0, 5), "db-primary", id: <db1>, kind: "database", ip: "10.0.2.21", icon: "servers/PostgreSQL_Server"),
  logical.host((2, 5), "db-replica", id: <db2>, kind: "database", ip: "10.0.2.22"),
  logical.host((3.3, 1), "Admin", id: <admin>, kind: "client"),

  logical.link(<net>, <fw>, label: "443/tcp"),
  logical.link(<fw>, <lb>),
  logical.link(<lb>, <web1>),
  logical.link(<lb>, <web2>),
  logical.link(<web1>, <db1>, label: "5432"),
  logical.link(<web2>, <db1>, label: "5432"),
  logical.link(<db1>, <db2>, kind: "replication", label: "WAL"),
  logical.link(<admin>, <fw>, kind: "vpn", label: "WireGuard"),

  logical.zone("DMZ", <lb>, <web1>, <web2>, kind: "dmz", subnet: "10.0.1.0/24", id: <dmz>),
  logical.zone("Data", <db1>, <db2>, kind: "private", subnet: "10.0.2.0/24"),
)

#v(1em)
#logical.legend()

#v(1em)
// Icons: bundled names or any image.
#logical.diagram(
  logical.host((0, 0), "ingress", id: <ing>, kind: "service", icon: "kubernetes/ing"),
  logical.host((1, 0), "web", id: <svc>, kind: "container", icon: "kubernetes/svc"),
  logical.host((2, 0), "web-7f9c", id: <pod>, kind: "container", icon: "kubernetes/pod"),
  logical.link(<ing>, <svc>),
  logical.link(<svc>, <pod>),
  logical.zone("namespace: shop", <ing>, <svc>, <pod>, kind: "cloud"),
)

#assert.eq(type(icons.icon("kubernetes/pod")), content)
