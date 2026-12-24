// A three-tier web application on AWS, drawn like draw.io's AWS diagrams.
//
// Needs the AWS icons in aws-icons/ (not in the repository):
//   just import-aws
//   typst compile --root . examples/aws.typ

#import "../src/lib.typ": logical
#import "../aws-icons/index.typ" as aws

#set page(width: auto, height: auto, margin: 1.5em)
#set text(size: 10pt)

// An AWS icon with its label below and no box around it.
#let svc(pos, name, id, icon, ..args) = logical.host(
  pos,
  name,
  id: id,
  kind: "service",
  icon: aws.icon(icon),
  icon-size: 2.8em,
  fill: none,
  inset: 2pt,
  width: 8.5em,
  ..args,
)
#let group(name) = aws.icon("aws-groups/" + name)

#logical.diagram(
  spacing: (4.5em, 2.6em),

  // Outside AWS
  svc((1, -6), "Users", <users>, "aws-resources/Users-Light"),

  // Edge services (global, so outside the region); WAF filters CloudFront
  svc((0, -4), "Route 53", <dns>, "aws-services/Amazon-Route-53"),
  svc((1, -4), "CloudFront", <cdn>, "aws-services/Amazon-CloudFront"),
  svc((2, -4), "AWS WAF", <waf>, "aws-services/AWS-WAF"),

  // VPC
  svc((1, -0.6), "Internet gateway", <igw>, "aws-resources/Amazon-VPC_Internet-Gateway"),
  svc((1, 2), "Application\nLoad Balancer", <alb>, "aws-resources/Elastic-Load-Balancing_Application-Load-Balancer"),
  svc((0, 1), "NAT gateway", <nat-a>, "aws-resources/Amazon-VPC_NAT-Gateway"),
  svc((2, 1), "NAT gateway", <nat-b>, "aws-resources/Amazon-VPC_NAT-Gateway"),
  svc((0, 3), "app-a", <app-a>, "aws-resources/Amazon-EC2_Instance", ip: "10.0.11.10"),
  svc((2, 3), "app-b", <app-b>, "aws-resources/Amazon-EC2_Instance", ip: "10.0.12.10"),
  svc((0, 5), "db (primary)", <db-a>, "aws-resources/Amazon-Aurora-PostgreSQL-Instance", ip: "10.0.21.5"),
  svc((2, 5), "db (standby)", <db-b>, "aws-resources/Amazon-Aurora-PostgreSQL-Instance", ip: "10.0.22.5"),

  // Regional services outside the VPC
  svc((3.6, 1), "S3 assets", <s3>, "aws-resources/Amazon-Simple-Storage-Service_Bucket"),
  svc((3.6, 3), "Secrets Manager", <secrets>, "aws-services/AWS-Secrets-Manager"),
  svc((3.6, 5), "CloudWatch", <cw>, "aws-services/Amazon-CloudWatch"),

  // Traffic
  logical.link(<users>, <dns>, label: "DNS", kind: "management"),
  logical.link(<users>, <cdn>, label: "HTTPS"),
  logical.link(<cdn>, <igw>),
  logical.link(<cdn>, <s3>, label: "static", bend: 25deg),
  logical.link(<igw>, <alb>),
  logical.link(<alb>, <app-a>, label: "8080", corner: "|-"),
  logical.link(<alb>, <app-b>, label: "8080", corner: "|-"),
  logical.link(<app-a>, <db-a>, label: "5432", label-pos: 0.3),
  logical.link(<app-b>, <db-a>, label: "5432", label-pos: 0.3),
  logical.link(<db-a>, <db-b>, kind: "replication", label: "sync"),
  logical.link(<app-b>, <secrets>, kind: "management"),

  // Groups, inner first; outer groups get lower layers.
  logical.zone("Public subnet", <nat-a>, kind: "public-subnet", id: <pub-a>, icon: group("Public-subnet")),
  logical.zone("Public subnet", <nat-b>, kind: "public-subnet", id: <pub-b>, icon: group("Public-subnet")),
  logical.zone("App subnet", <app-a>, kind: "private-subnet", id: <app-sn-a>, icon: group("Private-subnet")),
  logical.zone("App subnet", <app-b>, kind: "private-subnet", id: <app-sn-b>, icon: group("Private-subnet")),
  logical.zone("DB subnet", <db-a>, kind: "private-subnet", id: <db-sn-a>, icon: group("Private-subnet")),
  logical.zone("DB subnet", <db-b>, kind: "private-subnet", id: <db-sn-b>, icon: group("Private-subnet")),
  logical.zone("Availability Zone A", <pub-a>, <app-sn-a>, <db-sn-a>, kind: "availability-zone", id: <az-a>, layer: -3),
  logical.zone("Availability Zone B", <pub-b>, <app-sn-b>, <db-sn-b>, kind: "availability-zone", id: <az-b>, layer: -3),
  logical.zone("VPC", <igw>, <alb>, <az-a>, <az-b>, kind: "vpc", subnet: "10.0.0.0/16", id: <vpc>, layer: -4, icon: group("Virtual-private-cloud-VPC")),
  logical.zone("eu-west-1", <vpc>, <s3>, <secrets>, <cw>, kind: "region", id: <region>, layer: -5, icon: group("Region")),
  logical.zone("AWS Cloud", <region>, <dns>, <cdn>, <waf>, kind: "aws-cloud", layer: -6, icon: group("AWS-Cloud-logo")),
)
