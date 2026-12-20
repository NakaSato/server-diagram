#import "../src/lib.typ": *

#set page(width: auto, height: auto, margin: 1em)

#let node = server("web-01", kind: "nginx")
#assert.eq(type(node), content)

#node
#h(1em)
#server("db-01", kind: "postgres", fill: green.lighten(80%))
