output "web_acl_arn" {
  description = "ARN del web ACL, para asociarlo a la distribución de CloudFront"
  value       = aws_wafv2_web_acl.this.arn
}
