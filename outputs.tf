# ========================================
# Outputs
# ========================================

# Region 1 Outputs
output "region1_rds_address_a" {
  description = "RDS endpoint for Region 1 Instance A"
  value       = module.rds_region1_a.rds_endpoint
}

output "region1_rds_address_b" {
  description = "RDS endpoint for Region 1 Instance B"
  value       = module.rds_region1_b.rds_endpoint
}

output "region1_rds_address_c" {
  description = "RDS endpoint for Region 1 Instance C"
  value       = module.rds_region1_c.rds_endpoint
}

output "region1_parameter_group_a" {
  description = "Parameter group name for Region 1 Instance A"
  value       = module.rds_region1_a.parameter_group_name
}

output "region1_parameter_group_b" {
  description = "Parameter group name for Region 1 Instance B"
  value       = module.rds_region1_b.parameter_group_name
}

output "region1_parameter_group_c" {
  description = "Parameter group name for Region 1 Instance C"
  value       = module.rds_region1_c.parameter_group_name
}

# Region 2 Outputs
output "region2_rds_address_a" {
  description = "RDS endpoint for Region 2 Instance A"
  value       = module.rds_region2_a.rds_endpoint
}

output "region2_rds_address_b" {
  description = "RDS endpoint for Region 2 Instance B"
  value       = module.rds_region2_b.rds_endpoint
}

output "region2_rds_address_c" {
  description = "RDS endpoint for Region 2 Instance C"
  value       = module.rds_region2_c.rds_endpoint
}

output "region2_parameter_group_a" {
  description = "Parameter group name for Region 2 Instance A"
  value       = module.rds_region2_a.parameter_group_name
}

output "region2_parameter_group_b" {
  description = "Parameter group name for Region 2 Instance B"
  value       = module.rds_region2_b.parameter_group_name
}

output "region2_parameter_group_c" {
  description = "Parameter group name for Region 2 Instance C"
  value       = module.rds_region2_c.parameter_group_name
}

# Group Replication UUID
output "group_replication_uuid" {
  description = "Group Replication UUID"
  value       = local.group_uuid
}

# VPC Information
output "region1_vpc_id" {
  description = "VPC ID for Region 1"
  value       = module.vpc_region1.vpc_id
}

output "region2_vpc_id" {
  description = "VPC ID for Region 2"
  value       = module.vpc_region2.vpc_id
}

# Connection Summary
output "connection_summary" {
  description = "Connection information for all instances"
  value = {
    region1 = {
      instance_a = "mysql -h ${module.rds_region1_a.rds_endpoint} -u admin -p"
      instance_b = "mysql -h ${module.rds_region1_b.rds_endpoint} -u admin -p"
      instance_c = "mysql -h ${module.rds_region1_c.rds_endpoint} -u admin -p"
    }
    region2 = {
      instance_a = "mysql -h ${module.rds_region2_a.rds_endpoint} -u admin -p"
      instance_b = "mysql -h ${module.rds_region2_b.rds_endpoint} -u admin -p"
      instance_c = "mysql -h ${module.rds_region2_c.rds_endpoint} -u admin -p"
    }
  }
}




# ProxySQL Outputs - Region 1
output "region1_proxysql_endpoint" {
  description = "ProxySQL MySQL endpoint for Region 1"
  value       = module.proxysql_region1.mysql_endpoint
}

output "region1_proxysql_admin" {
  description = "ProxySQL admin endpoint for Region 1"
  value       = module.proxysql_region1.admin_endpoint
}

# ProxySQL Outputs - Region 2
output "region2_proxysql_endpoint" {
  description = "ProxySQL MySQL endpoint for Region 2"
  value       = module.proxysql_region2.mysql_endpoint
}

output "region2_proxysql_admin" {
  description = "ProxySQL admin endpoint for Region 2"
  value       = module.proxysql_region2.admin_endpoint
}