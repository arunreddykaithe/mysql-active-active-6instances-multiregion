variable "name_prefix" {
  description = "Prefix for resource names"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for ProxySQL instances"
  type        = list(string)
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to connect to ProxySQL"
  type        = list(string)
}

variable "instance_type" {
  description = "EC2 instance type for ProxySQL"
  type        = string
  default     = "t3.small"
}

variable "ha_enabled" {
  description = "Enable High Availability (2 ProxySQL instances)"
  type        = bool
  default     = true
}

variable "create_nlb" {
  description = "Create Network Load Balancer"
  type        = bool
  default     = true
}

variable "nlb_public" {
  description = "Make NLB public (internet-facing)"
  type        = bool
  default     = false
}

variable "mysql_servers" {
  description = "List of MySQL server endpoints (host:port)"
  type        = list(string)
}

variable "mysql_user" {
  description = "MySQL user for application connections"
  type        = string
}

variable "mysql_password" {
  description = "MySQL password for application connections"
  type        = string
  sensitive   = true
}

variable "monitor_user" {
  description = "MySQL user for ProxySQL monitoring"
  type        = string
  default     = "proxysql_monitor"
}

variable "monitor_password" {
  description = "MySQL password for ProxySQL monitoring"
  type        = string
  sensitive   = true
}

variable "admin_user" {
  description = "ProxySQL admin username"
  type        = string
  default     = "admin"
}

variable "admin_password" {
  description = "ProxySQL admin password"
  type        = string
  sensitive   = true
}

variable "group_replication_uuid" {
  description = "Group Replication UUID for health checks"
  type        = string
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}


variable "key_name" {
  description = "SSH key pair name for EC2 instances"
  type        = string
  default     = null
}