#import "../src/lib.typ": logical

#set page(width: auto, height: auto, margin: 1em)

// AWS groups, styled like draw.io's AWS library. Outer zones get lower layers.
#logical.diagram(
  spacing: (5em, 2.4em),
  logical.host((1, -2.2), "Users", id: <users>, kind: "client"),
  logical.host((1, 1), "alb", id: <alb>, kind: "load-balancer"),
  logical.host((0, 2), "web-a", id: <web-a>, kind: "vm", ip: "10.0.1.10"),
  logical.host((2, 2), "web-b", id: <web-b>, kind: "vm", ip: "10.0.2.10"),
  logical.host((0, 4), "db-primary", id: <db-a>, kind: "database", ip: "10.0.11.5"),
  logical.host((2, 4), "db-standby", id: <db-b>, kind: "database", ip: "10.0.12.5"),

  logical.link(<users>, <alb>, label: "443/tcp"),
  logical.link(<alb>, <web-a>),
  logical.link(<alb>, <web-b>),
  logical.link(<web-a>, <db-a>, label: "5432", label-pos: 0.35),
  logical.link(<db-a>, <db-b>, kind: "replication"),

  logical.zone("Public subnet", <web-a>, kind: "public-subnet", subnet: "10.0.1.0/24", id: <pub-a>),
  logical.zone("Public subnet", <web-b>, kind: "public-subnet", subnet: "10.0.2.0/24", id: <pub-b>),
  logical.zone("Private subnet", <db-a>, kind: "private-subnet", id: <priv-a>),
  logical.zone("Private subnet", <db-b>, kind: "private-subnet", id: <priv-b>),
  logical.zone("Security group", <db-a>, kind: "security-group", padding: 8pt, layer: -1),
  logical.zone("eu-west-1a", <pub-a>, <priv-a>, kind: "availability-zone", id: <az-a>, layer: -3),
  logical.zone("eu-west-1b", <pub-b>, <priv-b>, kind: "availability-zone", id: <az-b>, layer: -3),
  logical.zone("VPC", <alb>, <az-a>, <az-b>, kind: "vpc", subnet: "10.0.0.0/16", id: <vpc>, layer: -4),
  logical.zone("eu-west-1", <vpc>, kind: "region", id: <region>, layer: -5),
  logical.zone("AWS Cloud", <region>, kind: "aws-cloud", layer: -6),
)

#v(1em)
// Every AWS kind on its own, and a custom corner icon.
#for kind in logical.zone-kinds.keys().slice(logical.zone-kinds.keys().position(k => k == "aws-cloud")) {
  box(inset: 4pt, logical.diagram(
    logical.host((0, 0), kind, id: <h>, kind: "service"),
    logical.zone(kind, <h>, kind: kind),
  ))
}
#box(inset: 4pt, logical.diagram(
  logical.host((0, 0), "pod", id: <p>, kind: "container"),
  logical.zone("namespace", <p>, kind: "vpc", icon: "kubernetes/ns"),
))
