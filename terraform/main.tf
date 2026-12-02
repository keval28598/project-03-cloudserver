data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}


resource "aws_iam_role" "ec2_s3_access_role" {

  name = "cloudserver-s3-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })

}

resource "aws_iam_role_policy_attachment" "s3_read_policy" {

  role       = aws_iam_role.ec2_s3_access_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess"
}

resource "aws_iam_role_policy_attachment" "ssm_connect_policy" {
  role       = aws_iam_role.ec2_s3_access_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ec2_s3_profile" {

  name = "cloudserver-s3-profile"
  role = aws_iam_role.ec2_s3_access_role.name
}

resource "aws_security_group" "web_sg" {
  name   = "cloudserver-web-sg"
  vpc_id = data.aws_vpc.default.id


  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }

  egress {

    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

resource "aws_launch_template" "app_template" {
  name_prefix            = "cloudserver-template"
  image_id               = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web_sg.id]
  iam_instance_profile {
    name = aws_iam_instance_profile.ec2_s3_profile.name
  }
  user_data = base64encode(templatefile("${path.module}/userdata.sh", { s3_bucket_name = var.s3_bucket_name }))
}

resource "aws_autoscaling_group" "app_asg" {
  name                = "cloudserver-asg"
  vpc_zone_identifier = data.aws_subnets.default.ids
  desired_capacity    = var.asg_min_size
  min_size            = var.asg_min_size
  max_size            = var.asg_max_size
  launch_template {
    id      = aws_launch_template.app_template.id
    version = "$Latest"
  }
  target_group_arns     = [aws_lb_target_group.alb_tg.arn]
  health_check_type     = "ELB"
  health_check_grace_period = 120

  tag {
    key                 = "Name"
    value               = "CloudServer-Instance"
    propagate_at_launch = true
  }
}


resource "aws_security_group" "alb_sg" {
  name        = "cloudserver-alb-sg"
  description = "Allow public HTTP traffic to ALB"
  vpc_id      = data.aws_vpc.default.id


  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {

    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_lb" "alb_web" {
  name               = "cloudserver-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = data.aws_subnets.default.ids

  enable_deletion_protection = true


  tags = {
    Name = "cloudserver-alb"
  }
}


resource "aws_lb_target_group" "alb_tg" {
  name     = "cloudserver-alb-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    path                = "/health"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_listener" "alb_listner" {
  load_balancer_arn = aws_lb.alb_web.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.alb_tg.arn

  }
}


resource "aws_autoscaling_policy" "asg_tacking_policy"{
    name                   = "cloudserver-asg-tracking-policy"
    autoscaling_group_name = aws_autoscaling_group.app_asg.name
    policy_type            = "TargetTrackingScaling"
    estimated_instance_warmup = 120
    
    target_tracking_configuration {
        predefined_metric_specification {
        predefined_metric_type = "ASGAverageCPUUtilization"
        }
        target_value = 40.0
    }
}
