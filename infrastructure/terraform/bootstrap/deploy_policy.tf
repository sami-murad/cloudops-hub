# What a deployment may do. Expensive services are missing on purpose: no EC2 servers, no NAT
# Gateways, no EKS and no larger databases, even if somebody changes the Terraform code.

locals {
  deploy_statements = [
    {
      Sid    = "Network"
      Effect = "Allow"
      Action = [
        "ec2:Describe*", "ec2:Get*", "ec2:CreateTags", "ec2:DeleteTags",
        "ec2:CreateVpc", "ec2:DeleteVpc", "ec2:ModifyVpcAttribute",
        "ec2:CreateSubnet", "ec2:DeleteSubnet", "ec2:ModifySubnetAttribute",
        "ec2:CreateInternetGateway", "ec2:DeleteInternetGateway", "ec2:AttachInternetGateway", "ec2:DetachInternetGateway",
        "ec2:CreateRouteTable", "ec2:DeleteRouteTable", "ec2:AssociateRouteTable", "ec2:DisassociateRouteTable",
        "ec2:CreateRoute", "ec2:ReplaceRoute", "ec2:DeleteRoute",
        "ec2:CreateSecurityGroup", "ec2:DeleteSecurityGroup", "ec2:ModifySecurityGroupRules",
        "ec2:AuthorizeSecurityGroup*", "ec2:RevokeSecurityGroup*", "ec2:UpdateSecurityGroupRuleDescriptions*",
        "ec2:CreateVpcEndpoint", "ec2:ModifyVpcEndpoint", "ec2:DeleteVpcEndpoints",
      ]
      Resource  = "*"
      Condition = { StringEquals = { "aws:RequestedRegion" = local.region } }
    },
    {
      Sid       = "RegionalServices"
      Effect    = "Allow"
      Action    = ["elasticloadbalancing:*", "ecs:*", "rds:*", "cloudwatch:*"]
      Resource  = "*"
      Condition = { StringEquals = { "aws:RequestedRegion" = local.region } }
    },
    {
      Sid       = "OnlySmallDatabases"
      Effect    = "Deny"
      Action    = "rds:CreateDBInstance"
      Resource  = "*"
      Condition = { StringNotEquals = { "rds:DatabaseClass" = "db.t4g.micro" } }
    },
    {
      Sid      = "NoDatabaseClustersOrReservations"
      Effect   = "Deny"
      Action   = ["rds:CreateDBCluster", "rds:PurchaseReservedDBInstancesOffering"]
      Resource = "*"
    },
    {
      Sid      = "ContentDelivery"
      Effect   = "Allow"
      Action   = "cloudfront:*"
      Resource = "*"
    },
    {
      Sid      = "WebsiteBucket"
      Effect   = "Allow"
      Action   = "s3:*"
      Resource = ["arn:aws:s3:::${local.dev}-web-${local.account}", "arn:aws:s3:::${local.dev}-web-${local.account}/*"]
    },
    {
      Sid       = "FindState"
      Effect    = "Allow"
      Action    = "s3:ListBucket"
      Resource  = "arn:aws:s3:::${var.state_bucket}"
      Condition = { StringLike = { "s3:prefix" = ["dev/*"] } }
    },
    {
      Sid      = "UseDevStateOnly"
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
      Resource = "arn:aws:s3:::${var.state_bucket}/dev/*"
    },
    {
      Sid      = "Secrets"
      Effect   = "Allow"
      Action   = ["ssm:PutParameter", "ssm:GetParameter", "ssm:GetParameters", "ssm:DeleteParameter", "ssm:AddTagsToResource", "ssm:RemoveTagsFromResource", "ssm:ListTagsForResource"]
      Resource = "arn:aws:ssm:${local.region}:${local.account}:parameter/cloudops-hub/dev/*"
    },
    {
      Sid      = "ListOnly"
      Effect   = "Allow"
      Action   = ["ssm:DescribeParameters", "logs:DescribeLogGroups", "ecr:GetAuthorizationToken", "kms:ListAliases", "kms:DescribeKey"]
      Resource = "*"
    },
    {
      Sid      = "Logs"
      Effect   = "Allow"
      Action   = "logs:*"
      Resource = "arn:aws:logs:${local.region}:${local.account}:log-group:/${local.dev}/*"
    },
    {
      Sid      = "Alarms"
      Effect   = "Allow"
      Action   = "sns:*"
      Resource = "arn:aws:sns:${local.region}:${local.account}:${local.dev}-*"
    },
    {
      Sid    = "Images"
      Effect = "Allow"
      Action = [
        "ecr:BatchCheckLayerAvailability", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer", "ecr:DescribeImages", "ecr:DescribeImageScanFindings",
        "ecr:InitiateLayerUpload", "ecr:UploadLayerPart", "ecr:CompleteLayerUpload", "ecr:PutImage",
      ]
      Resource = aws_ecr_repository.api.arn
    },
    {
      Sid       = "CreateLimitedRoles"
      Effect    = "Allow"
      Action    = ["iam:CreateRole", "iam:PutRolePolicy"]
      Resource  = "arn:aws:iam::${local.account}:role/${local.dev}-*"
      Condition = { StringEquals = { "iam:PermissionsBoundary" = aws_iam_policy.boundary.arn } }
    },
    {
      Sid    = "ManageThoseRoles"
      Effect = "Allow"
      Action = [
        "iam:GetRole", "iam:DeleteRole", "iam:UpdateRole", "iam:UpdateRoleDescription", "iam:UpdateAssumeRolePolicy", "iam:TagRole", "iam:UntagRole",
        "iam:GetRolePolicy", "iam:DeleteRolePolicy", "iam:ListRolePolicies", "iam:ListAttachedRolePolicies", "iam:ListInstanceProfilesForRole",
      ]
      Resource = "arn:aws:iam::${local.account}:role/${local.dev}-*"
    },
    {
      Sid       = "GiveRolesToContainersOnly"
      Effect    = "Allow"
      Action    = "iam:PassRole"
      Resource  = "arn:aws:iam::${local.account}:role/${local.dev}-*"
      Condition = { StringEquals = { "iam:PassedToService" = "ecs-tasks.amazonaws.com" } }
    },
    {
      Sid       = "FirstUseOfServices"
      Effect    = "Allow"
      Action    = "iam:CreateServiceLinkedRole"
      Resource  = "arn:aws:iam::${local.account}:role/aws-service-role/*"
      Condition = { StringEquals = { "iam:AWSServiceName" = ["ecs.amazonaws.com", "elasticloadbalancing.amazonaws.com", "rds.amazonaws.com"] } }
    },
  ]
}

resource "aws_iam_role_policy" "deploy" {
  name   = "deploy-dev"
  role   = aws_iam_role.deploy.id
  policy = jsonencode({ Version = "2012-10-17", Statement = local.deploy_statements })
}
