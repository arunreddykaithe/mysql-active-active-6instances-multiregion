# 📋 Deployment Checklist - MySQL Active-Active

Use this checklist to ensure proper deployment and configuration.

## ✅ Pre-Deployment

### Environment Setup
- [ ] Terraform >= 1.0 installed and working
- [ ] AWS CLI configured with valid credentials
- [ ] MySQL client installed (version 8.0+)
- [ ] Access to both us-east-1 and us-west-2 regions confirmed
- [ ] IAM permissions verified (VPC, RDS, EC2, IAM roles)

### Network Planning
- [ ] Reviewed existing VPCs in both regions
- [ ] Confirmed CIDR ranges don't overlap (default: 10.10.0.0/24, 10.11.0.0/24)
- [ ] Verified CIDRs are all below 128.0.0.0 (required for peering)
- [ ] Planned IP allocation (32 IPs per subnet × 3 subnets = 96 IPs per region)

### Configuration Review
- [ ] Copied all 21 files to correct locations
- [ ] Edited `terraform.tfvars` with custom password
- [ ] Reviewed instance class (db.t3.medium default)
- [ ] Set appropriate `allowed_cidr_blocks` for security
- [ ] Decided on `db_publicly_accessible` setting
- [ ] Configured `skip_final_snapshot` based on environment


## ✅ Deployment Phase
Deploy Steps
Step 1: Initialize Terraform
bashterraform init
This will download the provider plugins and initialize modules.
Step 2: Review the Plan
bashterraform plan
Expected resources to be created:

2 VPCs (one per region)
6 subnets per VPC
2 VPC peering connections
6 RDS instances (3 per region)
6 parameter groups (one per RDS instance)
2 ProxySQL EC2 instances (one per region)
2 security groups for ProxySQL
2 IAM roles for ProxySQL
Total: ~35-40 resources

Step 3: Apply (Create Infrastructure)
bashterraform apply
This will take approximately 20-25 minutes:

VPCs/Networking: ~2 minutes
RDS instances: ~15-20 minutes (longest part)
ProxySQL EC2: ~3 minutes

Step 4: Verify Outputs
After terraform apply completes, check the outputs:
bashterraform output
```

**You should see:**
```
region1_rds_address_a = "mysql-active-us-east-2-a.xxx.us-east-2.rds.amazonaws.com"
region1_rds_address_b = "mysql-active-us-east-2-b.xxx.us-east-2.rds.amazonaws.com"
region1_rds_address_c = "mysql-active-us-east-2-c.xxx.us-east-2.rds.amazonaws.com"
region2_rds_address_a = "mysql-active-us-west-2-a.xxx.us-west-2.rds.amazonaws.com"
region2_rds_address_b = "mysql-active-us-west-2-b.xxx.us-west-2.rds.amazonaws.com"
region2_rds_address_c = "mysql-active-us-west-2-c.xxx.us-west-2.rds.amazonaws.com"

region1_proxysql_endpoint = "54.x.x.x"  # ProxySQL EC2 public IP
region2_proxysql_endpoint = "52.x.x.x"  # ProxySQL EC2 public IP

region1_proxysql_admin = "54.x.x.x:6032"
region2_proxysql_admin = "52.x.x.x:6032"
Step 5: Wait for ProxySQL to Configure
ProxySQL takes an additional ~2 minutes after the EC2 instance is up to:

Install ProxySQL
Configure MySQL servers
Create monitor user on RDS instances

Check ProxySQL setup logs:
bash# Get ProxySQL instance IP
PROXYSQL_IP=$(terraform output -raw region1_proxysql_endpoint)

# SSH to ProxySQL (or use Session Manager)
ssh -i your-key.pem ec2-user@$PROXYSQL_IP

# Check installation logs
sudo tail -f /var/log/proxysql-setup.log
Step 6: Setup Group Replication
Now run the setup script to configure Group Replication:
bashchmod +x scripts/setup_replication.sh
./scripts/setup_replication.sh
The script will:

Update all 6 parameter groups with group seeds
Wait for changes to propagate
Bootstrap Group Replication on Region 1 Instance A
Join the other 5 instances to the cluster
Verify cluster status
Test replication across all instances

Step 7: Verify ProxySQL is Working
After Group Replication is set up, test ProxySQL:
bash# Get ProxySQL endpoint
PROXYSQL_R1=$(terraform output -raw region1_proxysql_endpoint)

# Connect via ProxySQL
mysql -h $PROXYSQL_R1 -P 3306 -u admin -p

# Run a test query
mysql> SELECT @@hostname, @@server_id;
mysql> CREATE DATABASE test_proxysql;
mysql> USE test_proxysql;
mysql> CREATE TABLE test (id INT);
mysql> INSERT INTO test VALUES (1), (2), (3);
Check ProxySQL is distributing queries:
bash# Connect to ProxySQL admin
mysql -h $PROXYSQL_R1 -P 6032 -u admin -p'AdminSecure123!'

# Check connection stats
SELECT * FROM stats_mysql_connection_pool;

# Check which servers are active
SELECT hostgroup_id, hostname, port, status, Queries 
FROM stats_mysql_connection_pool;
Step 8: Test Active-Active Replication
Test writes from both regions:
bash# Write from Region 1 via ProxySQL
PROXYSQL_R1=$(terraform output -raw region1_proxysql_endpoint)
mysql -h $PROXYSQL_R1 -P 3306 -u admin -p << EOF
USE test_proxysql;
INSERT INTO test VALUES (100);
SELECT * FROM test;
EOF

# Read from Region 2 via ProxySQL
PROXYSQL_R2=$(terraform output -raw region2_proxysql_endpoint)
mysql -h $PROXYSQL_R2 -P 3306 -u admin -p << EOF
USE test_proxysql;
SELECT * FROM test;  # Should see value 100
INSERT INTO test VALUES (200);
EOF

# Verify on Region 1
mysql -h $PROXYSQL_R1 -P 3306 -u admin -p << EOF
USE test_proxysql;
SELECT * FROM test;  # Should see both 100 and 200
EOF
Troubleshooting
If ProxySQL isn't connecting to RDS:
bash# Check ProxySQL logs
ssh ec2-user@$PROXYSQL_IP
sudo journalctl -u proxysql -f

# Check if monitor user was created
mysql -h <rds-endpoint> -u admin -p
SELECT User, Host FROM mysql.user WHERE User='proxysql_monitor';
If Group Replication setup fails:
bash# Check individual RDS instance
mysql -h <rds-endpoint> -u admin -p
SHOW VARIABLES LIKE 'group_replication%';
SELECT * FROM performance_schema.replication_group_members;
Expected Costs
Monthly estimate:

6 RDS instances (db.t3.medium): ~$408/month
2 ProxySQL EC2 (t3.small): ~$30/month
VPC/Networking: ~$10/month
Total: ~$450/month

Ready to Deploy?
Run these commands:
bashterraform init
terraform plan  # Review what will be created
terraform apply # Type 'yes' to confirm