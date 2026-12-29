# Runs without an AWS account and creates nothing.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111122223333" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
  mock_data "aws_vpc" {
    defaults = { cidr_block = "10.20.0.0/16" }
  }
  mock_data "aws_ec2_managed_prefix_list" {
    defaults = { id = "pl-cloudfront" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::111122223333:role/test" }
  }
  mock_resource "aws_lb" {
    defaults = { arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:loadbalancer/app/test/1" }
  }
  mock_resource "aws_lb_listener" {
    defaults = { arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:listener/app/test/1/1" }
  }
  mock_resource "aws_lb_target_group" {
    defaults = { arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:targetgroup/test/1" }
  }
  mock_resource "aws_ecs_task_definition" {
    defaults = { arn = "arn:aws:ecs:us-east-1:111122223333:task-definition/test:1" }
  }
}

variables {
  name              = "test"
  vpc_id            = "vpc-1"
  public_subnet_ids = ["subnet-1", "subnet-2"]
  api_subnet_ids    = ["subnet-1", "subnet-2"]
  assign_public_ip  = true
  image             = "111122223333.dkr.ecr.us-east-1.amazonaws.com/cloudops-hub-api:abc1234"
  tasks             = 1
  environment       = { APP_ENV = "production" }
  secret_arns       = { JWT_SECRET = "arn:aws:ssm:us-east-1:111122223333:parameter/test/jwt-secret" }
  origin_secret     = "test-only-value"
  log_days          = 7

  permissions_boundary_arn = "arn:aws:iam::111122223333:policy/test-boundary"
  protect                  = false
}

run "only_cloudfront_and_the_load_balancer_get_in" {
  command = apply

  assert {
    condition = (
      aws_vpc_security_group_ingress_rule.cloudfront.prefix_list_id == "pl-cloudfront"
      && aws_vpc_security_group_ingress_rule.cloudfront.cidr_ipv4 == null
    )
    error_message = "The load balancer must accept only CloudFront addresses."
  }
  assert {
    condition = (
      aws_vpc_security_group_ingress_rule.from_load_balancer.referenced_security_group_id == aws_security_group.load_balancer.id
      && aws_vpc_security_group_ingress_rule.from_load_balancer.cidr_ipv4 == null
    )
    error_message = "The API must accept only the load balancer."
  }
  assert {
    condition     = aws_lb_listener.this.default_action[0].fixed_response[0].status_code == "403"
    error_message = "Requests without the secret header must be refused."
  }
}

run "container_is_locked_down" {
  command = apply

  assert {
    condition = alltrue([
      for container in jsondecode(aws_ecs_task_definition.api.container_definitions) :
      container.readonlyRootFilesystem && container.user == "10001:10001" && container.linuxParameters.capabilities.drop == ["ALL"]
    ])
    error_message = "The container must be read-only, not root, and without Linux capabilities."
  }
  assert {
    condition = alltrue([
      for item in jsondecode(aws_ecs_task_definition.api.container_definitions)[0].environment :
      !can(regex("(PASSWORD|SECRET|TOKEN)", item.name))
    ])
    error_message = "Secrets must come from Parameter Store, not from plain settings."
  }
  assert {
    condition = alltrue([
      for statement in jsondecode(aws_iam_role_policy.execution.policy).Statement :
      statement.Resource != "*" || statement.Action == "ecr:GetAuthorizationToken"
    ])
    error_message = "Only the registry sign-in may use the resource *."
  }
  assert {
    condition     = aws_iam_role.execution.permissions_boundary == "arn:aws:iam::111122223333:policy/test-boundary"
    error_message = "The role must have a permissions boundary."
  }
  assert {
    condition     = strcontains(aws_iam_role_policy.execution.policy, "repository/cloudops-hub-api\"")
    error_message = "The role must pull only this repository."
  }
}

run "latest_tag_is_refused" {
  command = plan

  variables {
    image = "111122223333.dkr.ecr.us-east-1.amazonaws.com/cloudops-hub-api:latest"
  }

  expect_failures = [var.image]
}

run "too_many_tasks_are_refused" {
  command = plan

  variables {
    tasks = 40
  }

  expect_failures = [var.tasks]
}
