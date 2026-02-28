# ---------------------------
# Security Group - ALB
# ---------------------------

resource "aws_security_group" "alb" {
    name        = "${local.name_prefix}-alb-sg"
    description = "Allow HTTP inbound traffic"
    vpc_id      = aws_vpc.this.id

    ingress {
        description = "Allow HTTP from Internet"
        from_port   = 80
        to_port     = 80
        protocol    = "tcp"
        cidr_blocks = ["0.0.0.0/0"]
    }

    egress {
        description = "Allow all outbound"
        from_port   = 0
        to_port     = 0
        protocol    = "-1"
        cidr_blocks = ["0.0.0.0/0"]
    }

    tags = merge(local.common_tags, {
        Name = "${local.name_prefix}-alb-sg"
    })
}

# ---------------------------
# Security Group - ECS
# ---------------------------

resource "aws_security_group" "ecs" {
    name        = "${local.name_prefix}-ecs-sg"
    description = "Allow traffic only from ALB"
    vpc_id      = aws_vpc.this.id

    ingress {
        description     = "Allow traffic from ALB"
        from_port       = 8080
        to_port         = 8080
        protocol        = "tcp"
        security_groups = [aws_security_group.alb.id]
    }

    egress {
        description = "Allow outbound for NAT access"
        from_port   = 0
        to_port     = 0
        protocol    = "-1"
        cidr_blocks = ["0.0.0.0/0"]
    }

    tags = merge(local.common_tags, {
        Name = "${local.name_prefix}-ecs-sg"
    })
}

# ---------------------------
# Application Load Balancer
# ---------------------------

resource "aws_lb" "this" {
    name               = "${local.name_prefix}-alb"
    internal           = false
    load_balancer_type = "application"
    security_groups    = [aws_security_group.alb.id]
    subnets            = aws_subnet.public[*].id

    tags = merge(local.common_tags, {
        Name = "${local.name_prefix}-alb"
    })
}

# ---------------------------
# Target Group
# ---------------------------

resource "aws_lb_target_group" "this" {
    name        = "${local.name_prefix}-tg"
    port        = 8080
    protocol    = "HTTP"
    target_type = "ip"
    vpc_id      = aws_vpc.this.id

    health_check {
        path                = "/readyz"
        matcher             = "200"
        interval            = 30
        timeout             = 5
        healthy_threshold   = 2
        unhealthy_threshold = 3
    }

    tags = merge(local.common_tags, {
        Name = "${local.name_prefix}-tg"
    })
}

# ---------------------------
# Listener
# ---------------------------

resource "aws_lb_listener" "http" {
    load_balancer_arn = aws_lb.this.arn
    port              = 80
    protocol          = "HTTP"

    default_action {
        type             = "forward"
        target_group_arn = aws_lb_target_group.this.arn
    }
}