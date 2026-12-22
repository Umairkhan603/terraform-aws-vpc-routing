mock_provider "aws" {}

run "check_layout" {
  command = plan

  assert {
    condition = aws_vpc.lab.cidr_block == "10.20.0.0/16" && length(aws_subnet.this) == 4 && alltrue([
      for k, expected in {
        public_a  = ["10.20.1.0/24", "us-east-1a"]
        public_b  = ["10.20.2.0/24", "us-east-1b"]
        private_a = ["10.20.11.0/24", "us-east-1a"]
        private_b = ["10.20.12.0/24", "us-east-1b"]
      } : aws_subnet.this[k].cidr_block == expected[0] && aws_subnet.this[k].availability_zone == expected[1] && !aws_subnet.this[k].map_public_ip_on_launch
    ])
    error_message = "Unexpected subnet layout or automatic public IPv4 assignment."
  }
}

run "verify_connections" {
  command = apply

  assert {
    condition = length(distinct(values(output.subnet_ids))) == 4 && length(distinct(values(output.route_table_ids))) == 2 && alltrue([
      for key, link in aws_route_table_association.this :
      link.subnet_id == output.subnet_ids[key] &&
      link.route_table_id == output.route_table_ids[split("_", key)[0]] &&
      aws_subnet.this[key].vpc_id == output.vpc_id
    ]) && length(aws_route_table_association.this) == 4
    error_message = "A subnet is missing or attached to the wrong route table."
  }

  assert {
    condition = (
      aws_route.internet.destination_cidr_block == "0.0.0.0/0" &&
      aws_route.internet.gateway_id == aws_internet_gateway.edge.id &&
      aws_internet_gateway.edge.vpc_id == output.vpc_id &&
      aws_route.internet.route_table_id == output.route_table_ids["public"]
    )
    error_message = "The default route must use the public table and the VPC internet gateway."
  }
}

run "reject_duplicate_zones" {
  command = plan
  variables {
    zones = ["us-east-1a", "us-east-1a"]
  }
  expect_failures = [var.zones]
}
