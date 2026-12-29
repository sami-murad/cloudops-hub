# Runs without an AWS account and creates nothing: AWS is replaced by a mock.
#   terraform test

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
  mock_data "aws_availability_zones" {
    defaults = { names = ["us-east-1a", "us-east-1b", "us-east-1c"] }
  }
  mock_data "aws_vpc" {
    defaults = { cidr_block = "10.20.0.0/16" }
  }
  # The provider checks the shape of these addresses even in a test.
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
  mock_resource "aws_ssm_parameter" {
    defaults = { arn = "arn:aws:ssm:us-east-1:111122223333:parameter/test" }
  }
  mock_resource "aws_cloudfront_function" {
    defaults = { arn = "arn:aws:cloudfront::111122223333:function/test" }
  }
  mock_resource "aws_cloudfront_distribution" {
    defaults = { arn = "arn:aws:cloudfront::111122223333:distribution/TEST" }
  }
  mock_resource "aws_sns_topic" {
    defaults = { arn = "arn:aws:sns:us-east-1:111122223333:test" }
  }
}

variables {
  environment      = "dev"
  production_grade = false
  image            = "111122223333.dkr.ecr.us-east-1.amazonaws.com/cloudops-hub-api:abc1234"
}

run "dev_has_no_expensive_extras" {
  command = plan

  assert {
    condition     = module.network.nat_gateway_count == 0
    error_message = "dev must not create a NAT Gateway (about 33 USD a month each)."
  }
  assert {
    condition     = output.deployment.assign_public_ip == "ENABLED"
    error_message = "Without NAT, the containers need a public address to reach AWS."
  }
  assert {
    condition     = module.monitoring.alarm_count <= 10
    error_message = "More than 10 alarms are not free."
  }
}

run "prod_is_private_and_redundant" {
  command = plan

  variables {
    environment      = "prod"
    production_grade = true
    domain = {
      website                      = "app.example.com"
      api_origin                   = "origin.example.com"
      cloudfront_certificate_arn   = "arn:aws:acm:us-east-1:111122223333:certificate/11111111-1111-1111-1111-111111111111"
      loadbalancer_certificate_arn = "arn:aws:acm:us-east-1:111122223333:certificate/22222222-2222-2222-2222-222222222222"
    }
  }

  assert {
    condition     = module.network.nat_gateway_count == 2
    error_message = "prod needs one NAT Gateway in each zone."
  }
  assert {
    condition     = output.deployment.assign_public_ip == "DISABLED"
    error_message = "prod containers must not have a public address."
  }
  assert {
    condition     = module.api.https
    error_message = "prod must use HTTPS between CloudFront and the load balancer."
  }
  assert {
    condition     = output.url == "https://app.example.com"
    error_message = "prod must use its own domain."
  }
}

run "prod_without_a_domain_is_refused" {
  command = plan

  variables {
    environment      = "prod"
    production_grade = true
  }

  expect_failures = [var.domain]
}

run "unknown_environment_is_refused" {
  command = plan

  variables {
    environment = "test"
  }

  expect_failures = [var.environment]
}
