# Runs without an AWS account and creates nothing.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b", "us-east-1c"] }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
}

variables {
  name        = "test"
  private_api = false
}

run "database_has_no_internet_route" {
  command = apply

  assert {
    condition     = length(aws_route_table.database.route) == 0
    error_message = "The database subnets must have no route out of the VPC."
  }
  assert {
    condition     = toset([for subnet in aws_subnet.database : subnet.availability_zone]) == toset(["us-east-1a", "us-east-1b"])
    error_message = "RDS needs subnets in two zones."
  }
  assert {
    condition     = length(aws_nat_gateway.this) == 0 && length(aws_eip.nat) == 0
    error_message = "NAT must be off by default, because it costs money every hour."
  }
}

run "subnets_do_not_overlap" {
  command = apply

  variables {
    private_api = true
  }

  assert {
    condition = length(distinct(concat(
      [for subnet in aws_subnet.public : subnet.cidr_block],
      [for subnet in aws_subnet.api : subnet.cidr_block],
      [for subnet in aws_subnet.database : subnet.cidr_block],
    ))) == 6
    error_message = "Every subnet needs its own address range."
  }
  assert {
    condition     = alltrue([for key, gateway in aws_nat_gateway.this : gateway.subnet_id == aws_subnet.public[key].id])
    error_message = "NAT Gateways belong in the public subnets."
  }
}
