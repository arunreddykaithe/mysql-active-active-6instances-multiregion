# ========================================
# Region 1: US-EAST-2 (3 RDS + ProxySQL)
# ========================================

module "vpc_region1" {
  source = "./modules/vpc"

  providers = {
    aws = aws.region1
  }

  name_prefix             = "${var.project_name}-${var.region1}"
  vpc_cidr                = var.region1_vpc_cidr
  subnet_cidrs            = var.region1_subnet_cidrs
  availability_zones      = local.region1_azs
  peer_vpc_cidr           = var.region2_vpc_cidr
  allowed_cidr_blocks     = var.allowed_cidr_blocks
  map_public_ip_on_launch = var.db_publicly_accessible

  tags = merge(
    local.common_tags,
    {
      Region = var.region1
    }
  )
}

# RDS Instance 1-A
module "rds_region1_a" {
  source = "./modules/rds"

  providers = {
    aws = aws.region1
  }

  name_prefix          = "${var.project_name}-${var.region1}-a"
  instance_identifier  = "${var.project_name}-${var.region1}-a"
  engine_version       = var.db_engine_version
  instance_class       = var.db_instance_class
  allocated_storage    = var.db_allocated_storage
  db_username          = var.db_username
  db_password          = var.db_password
  db_subnet_group_name = module.vpc_region1.db_subnet_group_name
  security_group_id    = module.vpc_region1.security_group_id
  publicly_accessible  = var.db_publicly_accessible

  backup_retention_period = var.db_backup_retention_period
  skip_final_snapshot     = var.skip_final_snapshot

  group_replication_uuid  = local.group_uuid
  group_replication_seeds = ""

  tags = merge(
    local.common_tags,
    {
      Region   = var.region1
      Instance = "A"
    }
  )

  depends_on = [module.vpc_region1]
}

# RDS Instance 1-B
module "rds_region1_b" {
  source = "./modules/rds"

  providers = {
    aws = aws.region1
  }

  name_prefix          = "${var.project_name}-${var.region1}-b"
  instance_identifier  = "${var.project_name}-${var.region1}-b"
  engine_version       = var.db_engine_version
  instance_class       = var.db_instance_class
  allocated_storage    = var.db_allocated_storage
  db_username          = var.db_username
  db_password          = var.db_password
  db_subnet_group_name = module.vpc_region1.db_subnet_group_name
  security_group_id    = module.vpc_region1.security_group_id
  publicly_accessible  = var.db_publicly_accessible

  backup_retention_period = var.db_backup_retention_period
  skip_final_snapshot     = var.skip_final_snapshot

  group_replication_uuid  = local.group_uuid
  group_replication_seeds = ""

  tags = merge(
    local.common_tags,
    {
      Region   = var.region1
      Instance = "B"
    }
  )

  depends_on = [module.vpc_region1]
}

# RDS Instance 1-C
module "rds_region1_c" {
  source = "./modules/rds"

  providers = {
    aws = aws.region1
  }

  name_prefix          = "${var.project_name}-${var.region1}-c"
  instance_identifier  = "${var.project_name}-${var.region1}-c"
  engine_version       = var.db_engine_version
  instance_class       = var.db_instance_class
  allocated_storage    = var.db_allocated_storage
  db_username          = var.db_username
  db_password          = var.db_password
  db_subnet_group_name = module.vpc_region1.db_subnet_group_name
  security_group_id    = module.vpc_region1.security_group_id
  publicly_accessible  = var.db_publicly_accessible

  backup_retention_period = var.db_backup_retention_period
  skip_final_snapshot     = var.skip_final_snapshot

  group_replication_uuid  = local.group_uuid
  group_replication_seeds = ""

  tags = merge(
    local.common_tags,
    {
      Region   = var.region1
      Instance = "C"
    }
  )

  depends_on = [module.vpc_region1]
}

# ProxySQL for Region 1
module "proxysql_region1" {
  source = "./modules/proxysql"

  providers = {
    aws = aws.region1
  }

  name_prefix         = "${var.project_name}-${var.region1}"
  vpc_id              = module.vpc_region1.vpc_id
  subnet_ids = module.vpc_region1.subnet_ids
  allowed_cidr_blocks = var.allowed_cidr_blocks

  instance_type = var.proxysql_instance_type
  ha_enabled    = var.proxysql_ha_enabled
  create_nlb    = var.proxysql_create_nlb
  nlb_public    = var.db_publicly_accessible

  key_name = "ark-key" 
  
  mysql_servers = [
    "${module.rds_region1_a.rds_endpoint}:3306",
    "${module.rds_region1_b.rds_endpoint}:3306",
    "${module.rds_region1_c.rds_endpoint}:3306"
  ]

  mysql_user             = var.db_username
  mysql_password         = var.db_password
  monitor_user           = var.proxysql_monitor_user
  monitor_password       = var.proxysql_monitor_password
  admin_user             = var.proxysql_admin_user
  admin_password         = var.proxysql_admin_password
  group_replication_uuid = local.group_uuid

  tags = merge(
    local.common_tags,
    {
      Region = var.region1
    }
  )

  depends_on = [
    module.rds_region1_a,
    module.rds_region1_b,
    module.rds_region1_c
  ]
}