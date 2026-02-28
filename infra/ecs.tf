# ---------------------------
# ECR Repository
# ---------------------------

resource "aws_ecr_repository" "this" {
    name = var.project_name

    image_scanning_configuration {
        scan_on_push = true
    }

    tags = merge(local.common_tags, {
        Name = "${local.name_prefix}-ecr"
    })
}

# ---------------------------
# ECS Cluster
# ---------------------------

resource "aws_ecs_cluster" "this" {
    name = "${local.name_prefix}-cluster"

    tags = merge(local.common_tags, {
        Name = "${local.name_prefix}-cluster"
    })
}

# ---------------------------
# ECS Service
# ---------------------------

data "aws_ecs_task_definition" "current" {
    task_definition = "drafty-bird-task"
}

resource "aws_ecs_service" "this" {
    name            = "${local.name_prefix}-service"
    cluster         = aws_ecs_cluster.this.id
    task_definition = data.aws_ecs_task_definition.current.arn
    desired_count   = 3
    launch_type     = "FARGATE"

    deployment_minimum_healthy_percent = 50
    deployment_maximum_percent         = 200

    deployment_circuit_breaker {
        enable   = true
        rollback = true
    }

    network_configuration {
        subnets          = aws_subnet.private[*].id
        security_groups  = [aws_security_group.ecs.id]
        assign_public_ip = false
    }

    load_balancer {
        target_group_arn = aws_lb_target_group.this.arn
        container_name   = "drafty-bird"
        container_port   = 8080
    }

    depends_on = [
        aws_lb_listener.http
    ]

    tags = merge(local.common_tags, {
        Name = "${local.name_prefix}-service"
    })
}