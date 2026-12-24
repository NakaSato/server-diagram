## CURRENT
- initial release
- `physical`: rack elevations (`rack`, `device`, `rack-row`, `legend`)
- `logical`: hosts, links and zones built on fletcher (`diagram`, `host`, `link`, `zone`, `legend`)
- `inventory`: describe devices once (in Typst or YAML) and draw the rack view, the network view and a table from it
- `icons`: bundled Servers (MIT) and Kubernetes (Apache 2.0 / CC BY 4.0) icons from icons.diagrams.net
- `just icon-sets`, `just get-icons`, `just import-aws`, `just import-azure`, `just import-icons`: import icons from icons.diagrams.net, AWS, Azure or any draw.io library
- AWS group zone kinds styled like draw.io's AWS library (`aws-cloud`, `region`, `vpc`, `public-subnet`, …), `zone(icon:)` for a corner icon, `host(fill: none)` for an icon without a box, and `examples/aws.typ`
- `inventory`: extra keys on a link (`marks`, `bend`, `label-pos`…) reach `logical.link`, also from YAML
- `examples/on-prem`: an on-premises Active Directory and SQL Server setup, drawn as network, racks and table
