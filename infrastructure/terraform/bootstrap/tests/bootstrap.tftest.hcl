# Runs without an AWS account and creates nothing.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111122223333" }
  }
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = { arn = "arn:aws:iam::111122223333:oidc-provider/token.actions.githubusercontent.com" }
  }
  mock_resource "aws_iam_policy" {
    defaults = { arn = "arn:aws:iam::111122223333:policy/cloudops-hub-boundary" }
  }
  mock_resource "aws_ecr_repository" {
    defaults = { arn = "arn:aws:ecr:us-east-1:111122223333:repository/cloudops-hub-api" }
  }
}

variables {
  alert_email    = "alerts@example.com"
  github_subject = "repo:owner@1/cloudops-hub@2:environment:aws-dev"
  state_bucket   = "state"
}

run "only_one_github_environment_can_sign_in" {
  command = apply

  assert {
    condition     = jsondecode(aws_iam_role.deploy.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == var.github_subject
    error_message = "The role must accept exactly one repository and environment."
  }
  assert {
    condition     = !can(jsondecode(aws_iam_role.deploy.assume_role_policy).Statement[0].Condition.StringLike)
    error_message = "Wildcards are not allowed in the trust policy."
  }
}

run "deployments_cannot_become_administrator_or_buy_servers" {
  command = apply

  assert {
    condition = alltrue([
      for action in flatten([for statement in local.deploy_statements : statement.Action if statement.Effect == "Allow"]) :
      !contains(["*", "iam:*", "ec2:*", "sts:*", "ec2:RunInstances", "ec2:CreateNatGateway", "iam:AttachRolePolicy", "iam:CreateUser", "iam:CreateAccessKey", "iam:PutRolePermissionsBoundary", "iam:DeleteRolePermissionsBoundary", "iam:CreatePolicyVersion"], action)
    ])
    error_message = "The deployment role has a dangerous permission."
  }
  assert {
    condition     = length(aws_iam_role_policy.deploy.policy) < 10240
    error_message = "AWS allows at most 10,240 characters for role policies."
  }
}

run "budget_counts_costs_before_credits" {
  command = apply

  assert {
    condition     = one(aws_budgets_budget.monthly.cost_types).include_credit == false
    error_message = "With credits included, no alert would arrive until they were gone."
  }
}

run "a_wildcard_subject_is_refused" {
  command = plan

  variables {
    github_subject = "repo:owner/*:*"
  }

  expect_failures = [var.github_subject]
}
