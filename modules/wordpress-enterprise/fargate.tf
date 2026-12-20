data "aws_iam_policy_document" "ecs_tasks_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# Used by ECS itself to pull the image, write logs and read the DB secrets
resource "aws_iam_role" "task_execution_role" {
  name               = "${var.environment}-task-execution-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume_role.json
  tags               = var.tags
}

resource "aws_iam_role_policy_attachment" "task_execution" {
  role       = aws_iam_role.task_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

data "aws_iam_policy_document" "task_execution_secrets" {
  statement {
    actions   = ["ssm:GetParameters"]
    resources = [aws_ssm_parameter.db_user.arn, aws_ssm_parameter.db_password.arn]
  }
}

resource "aws_iam_role_policy" "task_execution_secrets" {
  name   = "db-secrets"
  role   = aws_iam_role.task_execution_role.id
  policy = data.aws_iam_policy_document.task_execution_secrets.json
}

# Used by the WordPress container: mounting EFS and ECS Exec
resource "aws_iam_role" "task_role" {
  name               = "${var.environment}-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume_role.json
  tags               = var.tags
}

data "aws_iam_policy_document" "task" {
  statement {
    actions   = ["elasticfilesystem:ClientMount", "elasticfilesystem:ClientWrite", "elasticfilesystem:ClientRootAccess"]
    resources = [aws_efs_file_system.this.arn]
  }

  statement {
    actions = [
      "ssmmessages:CreateControlChannel",
      "ssmmessages:CreateDataChannel",
      "ssmmessages:OpenControlChannel",
      "ssmmessages:OpenDataChannel",
    ]
    resources = ["*"] # ssmmessages has no resource-level permissions
  }
}

resource "aws_iam_role_policy" "task" {
  name   = "wordpress"
  role   = aws_iam_role.task_role.id
  policy = data.aws_iam_policy_document.task.json
}

resource "aws_ecs_cluster" "this" {
  name = var.environment
}

resource "aws_security_group" "wordpress" {
  name        = "${var.environment}-wordpress"
  description = "WordPress Fargate tasks"
  vpc_id      = module.vpc.vpc_id
  tags        = var.tags
}

resource "aws_vpc_security_group_ingress_rule" "wordpress_from_alb" {
  security_group_id            = aws_security_group.wordpress.id
  description                  = "HTTP from the load balancer"
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.alb.id
}

# Open egress: plugin/theme updates, image pulls and AWS APIs (see .trivyignore)
resource "aws_vpc_security_group_egress_rule" "wordpress_all" {
  security_group_id = aws_security_group.wordpress.id
  description       = "All outbound traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_ecs_service" "this" {
  name                   = var.environment
  cluster                = aws_ecs_cluster.this.id
  task_definition        = aws_ecs_task_definition.this.arn
  desired_count          = var.min_tasks
  launch_type            = "FARGATE"
  platform_version       = "LATEST"
  enable_execute_command = true

  network_configuration {
    security_groups = [aws_security_group.wordpress.id]
    subnets         = module.vpc.private_subnets
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # A first boot copies WordPress onto the empty EFS volume before it can answer health checks
  health_check_grace_period_seconds = 300

  load_balancer {
    target_group_arn = module.alb.target_groups["wordpress"].arn
    container_name   = "wordpress"
    container_port   = 80
  }

  lifecycle {
    ignore_changes = [desired_count]
  }
}

resource "aws_ecs_task_definition" "this" {
  family                   = var.environment
  execution_role_arn       = aws_iam_role.task_execution_role.arn
  task_role_arn            = aws_iam_role.task_role.arn
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  container_definitions = jsonencode([{
    name      = "wordpress"
    image     = var.image
    essential = true

    portMappings = [{ containerPort = 80 }]

    secrets = [
      { name = "WORDPRESS_DB_USER", valueFrom = aws_ssm_parameter.db_user.arn },
      { name = "WORDPRESS_DB_PASSWORD", valueFrom = aws_ssm_parameter.db_password.arn },
    ]

    environment = [
      { name = "WORDPRESS_DB_HOST", value = aws_rds_cluster.this.endpoint },
      { name = "WORDPRESS_DB_NAME", value = "wordpress" },
      { name = "WORDPRESS_DEBUG", value = tostring(var.wp_debug) },
      {
        name = "WORDPRESS_CONFIG_EXTRA"
        value = join(" ", [
          # Aurora MySQL 8.4 requires TLS by default (require_secure_transport)
          "define( 'MYSQL_CLIENT_FLAGS', MYSQLI_CLIENT_SSL );",
          "define( 'WP_HOME', 'https://' . $_SERVER['HTTP_HOST'] . '/' );",
          "define( 'WP_SITEURL', 'https://' . $_SERVER['HTTP_HOST'] . '/' );",
          "define( 'WP_DEBUG_LOG', ${var.wp_debug_log ? "'/dev/stdout'" : "false"} );",
          var.wp_extra,
        ])
      },
    ]

    mountPoints = [{ containerPath = "/var/www/html", sourceVolume = "efs" }]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.wordpress.name
        awslogs-region        = data.aws_region.this.region
        awslogs-stream-prefix = "app"
      }
    }
  }])

  volume {
    name = "efs"
    efs_volume_configuration {
      file_system_id     = aws_efs_file_system.this.id
      transit_encryption = "ENABLED"
      authorization_config {
        iam = "ENABLED"
      }
    }
  }
}

resource "aws_cloudwatch_log_group" "wordpress" {
  name              = "/${var.environment}/fg-task"
  tags              = var.tags
  retention_in_days = 30
}

resource "aws_cloudwatch_metric_alarm" "cpu_utilization_high" {
  alarm_name          = "${var.environment}-high-CPU-utilization-ecs"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = "1"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = "60"
  statistic           = "Average"
  threshold           = 75

  dimensions = {
    ClusterName = aws_ecs_cluster.this.name
    ServiceName = aws_ecs_service.this.name
  }

  alarm_actions = [aws_appautoscaling_policy.scale_up.arn]
}

resource "aws_cloudwatch_metric_alarm" "cpu_utilization_low" {
  alarm_name          = "${var.environment}-low-CPU-utilization-ecs"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = "60"
  statistic           = "Average"
  threshold           = 30

  dimensions = {
    ClusterName = aws_ecs_cluster.this.name
    ServiceName = aws_ecs_service.this.name
  }

  alarm_actions = [aws_appautoscaling_policy.scale_down.arn]
}

resource "aws_appautoscaling_target" "this" {
  max_capacity       = var.max_tasks
  min_capacity       = var.min_tasks
  resource_id        = "service/${aws_ecs_cluster.this.name}/${aws_ecs_service.this.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

resource "aws_appautoscaling_policy" "scale_up" {
  name               = "${var.environment}-ecs-scale-up"
  policy_type        = "StepScaling"
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension
  service_namespace  = aws_appautoscaling_target.this.service_namespace

  step_scaling_policy_configuration {
    adjustment_type         = "ChangeInCapacity"
    cooldown                = 60
    metric_aggregation_type = "Average"

    step_adjustment {
      metric_interval_lower_bound = 0
      scaling_adjustment          = 1
    }
  }
}

resource "aws_appautoscaling_policy" "scale_down" {
  name               = "${var.environment}-ecs-scale-down"
  policy_type        = "StepScaling"
  resource_id        = aws_appautoscaling_target.this.resource_id
  scalable_dimension = aws_appautoscaling_target.this.scalable_dimension
  service_namespace  = aws_appautoscaling_target.this.service_namespace

  step_scaling_policy_configuration {
    adjustment_type         = "ChangeInCapacity"
    cooldown                = 300
    metric_aggregation_type = "Average"

    step_adjustment {
      metric_interval_upper_bound = 0
      scaling_adjustment          = -1
    }
  }
}

resource "aws_route53_record" "wordpress" {
  zone_id = data.aws_route53_zone.this.zone_id
  name    = local.alb_domain
  type    = "A"

  alias {
    name                   = module.alb.dns_name
    zone_id                = module.alb.zone_id
    evaluate_target_health = true
  }
}
