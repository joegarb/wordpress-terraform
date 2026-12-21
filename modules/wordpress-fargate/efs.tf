resource "aws_efs_file_system" "this" {
  creation_token = var.environment
  encrypted      = true
  tags           = var.tags
}

resource "aws_efs_mount_target" "this" {
  count          = length(module.vpc.private_subnets)
  file_system_id = aws_efs_file_system.this.id
  subnet_id      = module.vpc.private_subnets[count.index]
  security_groups = [
    aws_security_group.efs.id
  ]
}

resource "aws_security_group" "efs" {
  name        = "${var.environment}-efs"
  description = "WordPress EFS mount targets"
  vpc_id      = module.vpc.vpc_id
  tags        = var.tags
}

resource "aws_vpc_security_group_ingress_rule" "efs_from_wordpress" {
  security_group_id            = aws_security_group.efs.id
  description                  = "NFS from WordPress tasks"
  ip_protocol                  = "tcp"
  from_port                    = 2049
  to_port                      = 2049
  referenced_security_group_id = aws_security_group.wordpress.id
}
