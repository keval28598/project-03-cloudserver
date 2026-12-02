output "aws_launch_template" {
  description = "ID of the EC2 Launch Template"
  value       = aws_launch_template.app_template.id
}

output "aws_autoscaling_group" {
  description = "Name of the Auto Scaling Group"
  value       = aws_autoscaling_group.app_asg.name
}

output "alb_dns_name" {
  description = "Public DNS name of the Application Load Balancer"
  value       = aws_lb.alb_web.dns_name

}
output "target_group_arn" {
  description = "ARN of the ALB Target Group"
  value       = aws_lb_target_group.alb_tg.arn
}