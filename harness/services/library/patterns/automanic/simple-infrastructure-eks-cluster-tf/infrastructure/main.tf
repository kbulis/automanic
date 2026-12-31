locals {
  stage = terraform.workspace
}

data "aws_availability_zones" "available" {
  state = "available"
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  zone_limit         = 3
  availability_zones = slice(sort(data.aws_availability_zones.available.names), 0, min(local.zone_limit, length(data.aws_availability_zones.available.names)))
}

locals {
  cluster_version             = "1.37"
  cluster_log_retention_days  = 400
  cluster_public_access_cidrs = [for cidr in split(",", var.cluster_public_access_cidrs) : trimspace(cidr)]
  ingress_stage_domain        = "${local.stage}.${var.project}.${var.ingress_domain}"
}

resource "terraform_data" "preconditions" {
  lifecycle {
    precondition {
      condition     = length(local.availability_zones) >= 2
      error_message = "Choose a region with at least two availability zones; eks needs subnets in two."
    }
    precondition {
      condition     = length("${var.project}-${local.stage}-cluster-identity-") + random_string.random.length <= 64
      error_message = "Shorten project or stage; the cluster's iam role names can't exceed 64 characters."
    }
    precondition {
      condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", local.stage))
      error_message = "Name the stage with lowercase letters, digits and -, up to 63 characters; it's a label in the ingress certificate's domain."
    }
  }
}

data "aws_caller_identity" "me" {
}

resource "random_string" "random" {
  length  = 5
  special = false
  upper   = false
}

resource "aws_subnet" "public" {
  tags = {
    "kubernetes.io/role/elb" = "1"
  }
}

resource "aws_subnet" "private" {
  tags = {
    "kubernetes.io/role/internal-elb" = "1"
  }
}

resource "aws_iam_role" "cluster" {
  name = "${var.project}-${local.stage}-cluster-${random_string.random.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "cluster" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy",
    "arn:aws:iam::aws:policy/AmazonEKSComputePolicy",
    "arn:aws:iam::aws:policy/AmazonEKSBlockStoragePolicyV2",
    "arn:aws:iam::aws:policy/AmazonEKSLoadBalancingPolicy",
    "arn:aws:iam::aws:policy/AmazonEKSNetworkingPolicy"
  ])
  role       = aws_iam_role.cluster.name
  policy_arn = each.value
}

resource "aws_iam_role" "cluster_nodes" {
  name = "${var.project}-${local.stage}-cluster-nodes-${random_string.random.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "cluster_nodes" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodeMinimalPolicy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
  ])
  role       = aws_iam_role.cluster_nodes.name
  policy_arn = each.value
}

resource "aws_cloudwatch_log_group" "cluster" {
  name              = "/aws/eks/${var.project}-${local.stage}-cluster/cluster"
  retention_in_days = local.cluster_log_retention_days
}

resource "aws_eks_cluster" "shared" {
  name                          = "${var.project}-${local.stage}-cluster"
  role_arn                      = aws_iam_role.cluster.arn
  version                       = local.cluster_version
  bootstrap_self_managed_addons = false
  enabled_cluster_log_types     = ["audit", "authenticator"]
  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = false
  }
  upgrade_policy {
    support_type = "STANDARD"
  }
  compute_config {
    enabled       = true
    node_pools    = ["general-purpose", "system"]
    node_role_arn = aws_iam_role.cluster_nodes.arn
  }
  kubernetes_network_config {
    elastic_load_balancing {
      enabled = true
    }
  }
  storage_config {
    block_storage {
      enabled = true
    }
  }
  vpc_config {
    subnet_ids              = [for zone in local.availability_zones : aws_subnet.private[zone].id]
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = local.cluster_public_access_cidrs
  }
  lifecycle {
    ignore_changes = [
      version
    ]
  }
  depends_on = [
    aws_cloudwatch_log_group.cluster,
    aws_iam_role_policy_attachment.cluster,
    aws_iam_role_policy_attachment.cluster_nodes,
    aws_route.private_nat
  ]
}

data "aws_iam_user" "cicd" {
  for_each  = toset(var.cicd_user == "" ? [] : [var.cicd_user])
  user_name = each.value
}

resource "aws_iam_role" "cluster_manager" {
  name = "${var.project}-${local.stage}-cluster-manager-${random_string.random.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        AWS = concat(
          ["arn:aws:iam::${data.aws_caller_identity.me.account_id}:root"],
          [for user in data.aws_iam_user.cicd : user.arn]
        )
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "cluster_manager" {
  name = "cluster-manager"
  role = aws_iam_role.cluster_manager.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "eks:DescribeCluster"
      ]
      Resource = aws_eks_cluster.shared.arn
    }]
  })
}

resource "aws_eks_access_entry" "cluster_manager" {
  cluster_name  = aws_eks_cluster.shared.name
  principal_arn = aws_iam_role.cluster_manager.arn
}

resource "aws_eks_access_policy_association" "cluster_manager" {
  cluster_name  = aws_eks_cluster.shared.name
  principal_arn = aws_eks_access_entry.cluster_manager.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
  access_scope {
    type = "cluster"
  }
}

resource "aws_iam_role" "cluster_identity" {
  name = "${var.project}-${local.stage}-cluster-identity-${random_string.random.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
      Condition = {
        ArnEquals = {
          "aws:SourceArn" = aws_eks_cluster.shared.arn
        }
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.me.account_id
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "cluster_identity" {
  role       = aws_iam_role.cluster_identity.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEFSCSIDriverPolicy"
}

data "aws_eks_addon_version" "efs_csi_driver" {
  addon_name         = "aws-efs-csi-driver"
  kubernetes_version = aws_eks_cluster.shared.version
}

resource "aws_eks_addon" "efs_csi_driver" {
  cluster_name                = aws_eks_cluster.shared.name
  addon_name                  = "aws-efs-csi-driver"
  addon_version               = data.aws_eks_addon_version.efs_csi_driver.version
  resolve_conflicts_on_update = "OVERWRITE"
  pod_identity_association {
    role_arn        = aws_iam_role.cluster_identity.arn
    service_account = "efs-csi-controller-sa"
  }
  depends_on = [
    aws_iam_role_policy_attachment.cluster_identity
  ]
}

data "aws_eks_addon_version" "metrics_server" {
  addon_name         = "metrics-server"
  kubernetes_version = aws_eks_cluster.shared.version
}

resource "aws_eks_addon" "metrics_server" {
  cluster_name                = aws_eks_cluster.shared.name
  addon_name                  = "metrics-server"
  addon_version               = data.aws_eks_addon_version.metrics_server.version
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_iam_role" "cluster_dns" {
  name = "${var.project}-${local.stage}-cluster-dns-${random_string.random.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
      Condition = {
        ArnEquals = {
          "aws:SourceArn" = aws_eks_cluster.shared.arn
        }
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.me.account_id
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "cluster_dns" {
  name = "cluster-dns"
  role = aws_iam_role.cluster_dns.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "route53:ChangeResourceRecordSets"
        ]
        Resource = "arn:aws:route53:::hostedzone/*"
        Condition = {
          "ForAllValues:StringEquals" = {
            "route53:ChangeResourceRecordSetsRecordTypes" = ["A", "AAAA", "TXT"]
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "route53:ListResourceRecordSets",
          "route53:ListTagsForResources"
        ]
        Resource = "arn:aws:route53:::hostedzone/*"
      },
      {
        Effect = "Allow"
        Action = [
          "route53:ListHostedZones"
        ]
        Resource = "*"
      }
    ]
  })
}

data "aws_eks_addon_version" "external_dns" {
  addon_name         = "external-dns"
  kubernetes_version = aws_eks_cluster.shared.version
}

resource "aws_eks_addon" "external_dns" {
  cluster_name                = aws_eks_cluster.shared.name
  addon_name                  = "external-dns"
  addon_version               = data.aws_eks_addon_version.external_dns.version
  resolve_conflicts_on_update = "OVERWRITE"
  namespace_config {
    namespace = "external-dns"
  }
  configuration_values = jsonencode({
    policy             = "sync"
    txtOwnerId         = aws_eks_cluster.shared.name
    sources            = ["ingress"]
    managedRecordTypes = ["A", "AAAA"]
    extraArgs          = ["--aws-zone-type=public"]
  })
  pod_identity_association {
    role_arn        = aws_iam_role.cluster_dns.arn
    service_account = "external-dns"
  }
  depends_on = [
    aws_iam_role_policy.cluster_dns
  ]
}

resource "aws_iam_role" "cluster_logs" {
  name = "${var.project}-${local.stage}-cluster-logs-${random_string.random.result}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
      Condition = {
        ArnEquals = {
          "aws:SourceArn" = aws_eks_cluster.shared.arn
        }
        StringEquals = {
          "aws:SourceAccount" = data.aws_caller_identity.me.account_id
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "cluster_logs" {
  role       = aws_iam_role.cluster_logs.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_cloudwatch_log_group" "cluster_logs" {
  for_each          = toset(["application", "dataplane", "host"])
  name              = "/aws/containerinsights/${aws_eks_cluster.shared.name}/${each.key}"
  retention_in_days = local.cluster_log_retention_days
}

data "aws_eks_addon_version" "cloudwatch_observability" {
  addon_name         = "amazon-cloudwatch-observability"
  kubernetes_version = aws_eks_cluster.shared.version
}

resource "aws_eks_addon" "cloudwatch_observability" {
  cluster_name                = aws_eks_cluster.shared.name
  addon_name                  = "amazon-cloudwatch-observability"
  addon_version               = data.aws_eks_addon_version.cloudwatch_observability.version
  resolve_conflicts_on_update = "OVERWRITE"
  configuration_values = jsonencode({
    containerLogs         = { enabled = true }
    containerInsights     = { enabled = false }
    applicationSignals    = { enabled = false }
    otlp                  = { enabled = false }
    otelContainerInsights = { enabled = false }
    otelPrometheusMonitor = { enabled = false }
    kubeStateMetrics      = { enabled = false }
    nodeExporter          = { enabled = false }
    dcgmExporter          = { enabled = false }
    neuronMonitor         = { enabled = false }
  })
  pod_identity_association {
    role_arn        = aws_iam_role.cluster_logs.arn
    service_account = "cloudwatch-agent"
  }
  depends_on = [
    aws_iam_role_policy_attachment.cluster_logs,
    aws_cloudwatch_log_group.cluster_logs
  ]
}

data "aws_route53_zone" "ingress" {
  name         = "${var.ingress_domain}."
  private_zone = false
}

resource "aws_acm_certificate" "ingress" {
  domain_name       = "*.${local.ingress_stage_domain}"
  validation_method = "DNS"
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "ingress_validation" {
  for_each = {
    for option in aws_acm_certificate.ingress.domain_validation_options : option.domain_name => option
  }
  zone_id         = data.aws_route53_zone.ingress.zone_id
  name            = each.value.resource_record_name
  type            = each.value.resource_record_type
  ttl             = 600
  records         = [each.value.resource_record_value]
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "ingress" {
  certificate_arn         = aws_acm_certificate.ingress.arn
  validation_record_fqdns = [for record in aws_route53_record.ingress_validation : record.fqdn]
}
