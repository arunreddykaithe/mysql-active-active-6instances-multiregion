# ========================================
# ProxySQL Module
# MySQL-aware load balancer for Group Replication
# ========================================

# Data: Get latest Amazon Linux 2023 AMI
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Security Group for ProxySQL
resource "aws_security_group" "proxysql" {
  name        = "${var.name_prefix}-proxysql-sg"
  description = "Security group for ProxySQL instances"
  vpc_id      = var.vpc_id

  # MySQL port from applications
  ingress {
    description = "MySQL from allowed CIDR blocks"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  # ProxySQL Admin port (for management)
  ingress {
    description = "ProxySQL Admin from allowed CIDR blocks"
    from_port   = 6032
    to_port     = 6032
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  # SSH access
  ingress {
    description = "SSH from allowed CIDR blocks"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_cidr_blocks
  }

  # Allow all outbound
  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name = "${var.name_prefix}-proxysql-sg"
    }
  )
}

# IAM Role for ProxySQL instances
resource "aws_iam_role" "proxysql" {
  name = "${var.name_prefix}-proxysql-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = var.tags
}

# IAM Instance Profile
resource "aws_iam_instance_profile" "proxysql" {
  name = "${var.name_prefix}-proxysql-profile"
  role = aws_iam_role.proxysql.name
}

# Attach SSM policy for Session Manager access
resource "aws_iam_role_policy_attachment" "proxysql_ssm" {
  role       = aws_iam_role.proxysql.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Create user data script
locals {
  user_data = templatefile("${path.module}/templates/proxysql_userdata.sh.tpl", {
    mysql_servers         = var.mysql_servers
    mysql_user           = var.mysql_user
    mysql_password       = var.mysql_password
    monitor_user         = var.monitor_user
    monitor_password     = var.monitor_password
    admin_user           = var.admin_user
    admin_password       = var.admin_password
    group_replication_uuid = var.group_replication_uuid
  })
}

# ProxySQL Instance 1
resource "aws_instance" "proxysql_1" {
  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.proxysql.id]
  iam_instance_profile   = aws_iam_instance_profile.proxysql.name
  
  key_name = var.key_name  

  user_data = local.user_data

  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
  }

  tags = merge(
    var.tags,
    {
      Name     = "${var.name_prefix}-proxysql-1"
      Instance = "primary"
    }
  )
}

# ProxySQL Instance 2 (for HA)
resource "aws_instance" "proxysql_2" {
  count = var.ha_enabled ? 1 : 0

  ami                    = data.aws_ami.amazon_linux_2023.id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_ids[1]
  vpc_security_group_ids = [aws_security_group.proxysql.id]
  iam_instance_profile   = aws_iam_instance_profile.proxysql.name

  key_name = var.key_name
  
  user_data = local.user_data

  root_block_device {
    volume_type = "gp3"
    volume_size = 30
    encrypted   = true
  }

  tags = merge(
    var.tags,
    {
      Name     = "${var.name_prefix}-proxysql-2"
      Instance = "secondary"
    }
  )
}

# Network Load Balancer
resource "aws_lb" "proxysql" {
  count = var.create_nlb ? 1 : 0

  name               = "${var.name_prefix}-proxysql-nlb"
  internal           = !var.nlb_public
  load_balancer_type = "network"
  subnets            = var.subnet_ids

  enable_deletion_protection = false
  enable_cross_zone_load_balancing = true

  tags = merge(
    var.tags,
    {
      Name = "${var.name_prefix}-proxysql-nlb"
    }
  )
}

# Target Group for MySQL
resource "aws_lb_target_group" "mysql" {
  count = var.create_nlb ? 1 : 0

  name     = "${var.name_prefix}-mysql-tg"
  port     = 3306
  protocol = "TCP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 3
    unhealthy_threshold = 3
    timeout             = 10
    interval            = 30
    protocol            = "TCP"
    port                = 3306
  }

  deregistration_delay = 30

  tags = merge(
    var.tags,
    {
      Name = "${var.name_prefix}-mysql-tg"
    }
  )
}

# Listener for MySQL
resource "aws_lb_listener" "mysql" {
  count = var.create_nlb ? 1 : 0

  load_balancer_arn = aws_lb.proxysql[0].arn
  port              = 3306
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.mysql[0].arn
  }
}

# Target Group Attachments
resource "aws_lb_target_group_attachment" "proxysql_1" {
  count = var.create_nlb ? 1 : 0

  target_group_arn = aws_lb_target_group.mysql[0].arn
  target_id        = aws_instance.proxysql_1.id
  port             = 3306
}

resource "aws_lb_target_group_attachment" "proxysql_2" {
  count = var.create_nlb && var.ha_enabled ? 1 : 0

  target_group_arn = aws_lb_target_group.mysql[0].arn
  target_id        = aws_instance.proxysql_2[0].id
  port             = 3306
}