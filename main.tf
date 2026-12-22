variable "zones" {
  description = "Two distinct standard availability zones in us-east-1."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]

  validation {
    condition     = length(var.zones) == 2 && length(distinct(var.zones)) == 2 && alltrue([for z in var.zones : can(regex("^us-east-1[a-z]$", z))])
    error_message = "Choose two different us-east-1 availability zones."
  }
}

locals {
  cidr = "10.20.0.0/16"
  layout = {
    public_a  = { number = 1, zone = 0, tier = "public" }
    public_b  = { number = 2, zone = 1, tier = "public" }
    private_a = { number = 11, zone = 0, tier = "private" }
    private_b = { number = 12, zone = 1, tier = "private" }
  }
}

resource "aws_vpc" "lab" {
  cidr_block           = local.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "lab05" }
}

resource "aws_subnet" "this" {
  for_each                = local.layout
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = cidrsubnet(local.cidr, 8, each.value.number)
  availability_zone       = var.zones[each.value.zone]
  map_public_ip_on_launch = false
  tags                    = { Name = "lab05-${each.key}", Tier = each.value.tier }
}

resource "aws_internet_gateway" "edge" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "lab05-edge" }
}

resource "aws_route_table" "tier" {
  for_each = toset(["public", "private"])
  vpc_id   = aws_vpc.lab.id
  tags     = { Name = "lab05-${each.key}" }
}

resource "aws_route" "internet" {
  route_table_id         = aws_route_table.tier["public"].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.edge.id
}

resource "aws_route_table_association" "this" {
  for_each       = local.layout
  subnet_id      = aws_subnet.this[each.key].id
  route_table_id = aws_route_table.tier[each.value.tier].id
}

output "vpc_id" {
  value = aws_vpc.lab.id
}

output "subnet_ids" {
  value = { for name, subnet in aws_subnet.this : name => subnet.id }
}

output "route_table_ids" {
  value = { for name, table in aws_route_table.tier : name => table.id }
}
