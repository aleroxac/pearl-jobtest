# ---------------------------
# ECR Repository URL
# ---------------------------

output "ecr_repository_url" {
    description = "ECR repository URL"
    value       = aws_ecr_repository.this.repository_url
}

# ---------------------------
# App Auto Scaling Target
# ---------------------------

resource "aws_appautoscaling_target" "ecs" {
    max_capacity       = 6
    min_capacity       = 2
    resource_id        = "service/${aws_ecs_cluster.this.name}/${aws_ecs_service.this.name}"
    scalable_dimension = "ecs:service:DesiredCount"
    service_namespace  = "ecs"
}

# ---------------------------
# Target Tracking Policy (CPU)
# ---------------------------

resource "aws_appautoscaling_policy" "cpu" {
    name               = "${local.name_prefix}-cpu-scaling"
    policy_type        = "TargetTrackingScaling"
    resource_id        = aws_appautoscaling_target.ecs.resource_id
    scalable_dimension = aws_appautoscaling_target.ecs.scalable_dimension
    service_namespace  = aws_appautoscaling_target.ecs.service_namespace

    target_tracking_scaling_policy_configuration {
        target_value = 60.0

        predefined_metric_specification {
        predefined_metric_type = "ECSServiceAverageCPUUtilization"
        }

        scale_in_cooldown  = 60
        scale_out_cooldown = 60
    }
}