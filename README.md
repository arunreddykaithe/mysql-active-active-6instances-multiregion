# MySQL Active-Active Multi-Region Cluster

A production-ready, multi-region MySQL database cluster with active-active replication across AWS regions using RDS MySQL Group Replication and ProxySQL.

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    Multi-Region Active-Active MySQL                     │
└─────────────────────────────────────────────────────────────────────────┘

Region 1: us-east-2              ←→ VPC Peering ←→       Region 2: us-west-2
VPC: 10.10.0.0/24                                         VPC: 10.11.0.0/24

┌──────────────────────┐                                 ┌──────────────────────┐
│  ProxySQL (t3.small) │                                 │  ProxySQL (t3.small) │
│  Single Endpoint     │                                 │  Single Endpoint     │
│  Port 3306: MySQL    │                                 │  Port 3306: MySQL    │
│  Port 6032: Admin    │                                 │  Port 6032: Admin    │
└──────────┬───────────┘                                 └──────────┬───────────┘
           │                                                        │
    ┌──────┴─────┬─────────┐                              ┌────────┴─────┬─────────┐
    │            │         │                              │              │         │
┌───▼───┐   ┌───▼───┐  ┌──▼────┐                    ┌────▼───┐    ┌────▼───┐  ┌──▼────┐
│RDS-A  │   │RDS-B  │  │RDS-C  │                    │RDS-A   │    │RDS-B   │  │RDS-C  │
│AZ-2a  │   │AZ-2b  │  │AZ-2c  │                    │AZ-2a   │    │AZ-2b   │  │AZ-2c  │
│PRIMARY│   │PRIMARY│  │PRIMARY│                    │PRIMARY │    │PRIMARY │  │PRIMARY│
│ONLINE │   │ONLINE │  │ONLINE │                    │ONLINE  │    │ONLINE  │  │ONLINE │
└───────┘   └───────┘  └───────┘                    └────────┘    └────────┘  └───────┘
     │           │          │                              │            │          │
     └───────────┴──────────┴──────────────────────────────┴────────────┴──────────┘
                                Group Replication
                           (All 6 instances synchronized)
```

## ✨ Features

### High Availability
- **6 MySQL instances** across 2 AWS regions (3 per region)
- **Active-active writes** - all instances accept read and write operations
- **Automatic failover** - survives AZ and region failures
- **No single point of failure** - continues operating if 2-3 instances fail
- **Cross-region replication** - sub-second synchronization

### Performance & Scalability
- **ProxySQL integration** - intelligent query routing and connection pooling
- **Single endpoint per region** - simplified application configuration
- **Connection multiplexing** - 1000s of app connections → 100s of DB connections
- **Health monitoring** - automatic removal of failed instances from rotation
- **Query caching** - reduce database load

### Production Ready
- **Terraform managed** - infrastructure as code
- **Automated setup** - one-command deployment
- **Comprehensive testing** - automated test scripts
- **Security hardened** - VPC isolation, encrypted storage, SSL connections
- **Monitoring ready** - ProxySQL stats and MySQL performance schema

## 📊 Components

| Component | Count | Type | Purpose |
|-----------|-------|------|---------|
| **RDS MySQL** | 6 | db.t3.medium | Database instances with Group Replication |
| **ProxySQL** | 2 | t3.small EC2 | Load balancing and connection pooling |
| **VPC** | 2 | - | Network isolation per region |
| **Subnets** | 6 | /27 (32 IPs) | 3 per region across AZs |
| **VPC Peering** | 1 | - | Cross-region connectivity |
| **Security Groups** | 4 | - | Network access control |

## 💰 Cost Estimate

| Resource | Monthly Cost |
|----------|-------------|
| 6x RDS db.t3.medium (100GB) | ~$408 |
| 2x EC2 t3.small (ProxySQL) | ~$30 |
| VPC Peering & Data Transfer | ~$10-20 |
| **Total** | **~$450/month** |

## 🚀 Quick Start

### Prerequisites

- **AWS CLI** configured with credentials
- **Terraform** >= 1.0
- **MySQL Client** installed locally
- **SSH key pair** in `~/.ssh/id_rsa` (or customize)

### 1. Clone and Configure

```bash
# Clone the repository
git clone <your-repo>
cd mysql-active-active-6instances-multiregion

# Review and customize terraform.tfvars
cp terraform.tfvars.example terraform.tfvars
vim terraform.tfvars
```

**Important settings to customize:**

```hcl
# terraform.tfvars
db_password = "YourSecurePassword123!"  # CHANGE THIS
proxysql_monitor_password = "MonitorPassword123!"  # CHANGE THIS
proxysql_admin_password = "AdminPassword123!"  # CHANGE THIS

# Security
allowed_cidr_blocks = ["YOUR.IP.ADDRESS/32"]  # Restrict access
db_publicly_accessible = false  # Set to false for production

# Optional: Enable snapshots
skip_final_snapshot = false  # Recommended for production
```

### 2. Deploy Infrastructure

```bash
# Initialize Terraform
terraform init

# Review the execution plan
terraform plan

# Deploy (takes ~20-25 minutes)
terraform apply

# Expected output:
# - 6 RDS instances created
# - 2 ProxySQL instances configured
# - VPC peering established
# - All networking configured
```

**What to expect during deployment:**
- **Minutes 0-3:** VPCs, subnets, security groups created
- **Minutes 3-20:** RDS instances provisioning (longest step)
- **Minutes 20-25:** ProxySQL instances launching and configuring

### 3. Setup Group Replication

```bash
# Run the setup script
./scripts/setup_replication.sh

# You'll be prompted for:
# 1. RDS database password
# 2. Group Replication user password

# The script will:
# - Configure all 6 parameter groups
# - Bootstrap Group Replication on Region 1-A
# - Join the other 5 instances to the cluster
# - Verify all instances are ONLINE
# - Create test database and verify replication
```

**What to expect:**
- Setup takes ~5-7 minutes
- You'll see status updates for each step
- All 6 instances should show as "ONLINE" and "PRIMARY"
- Test data will be replicated across all instances

### 4. Verify Deployment

```bash
# Run comprehensive tests
./scripts/test_replication.sh

# Tests performed:
# ✓ Cluster membership (6 instances ONLINE)
# ✓ Write via ProxySQL Region 1 → Read from Region 2
# ✓ Write via ProxySQL Region 2 → Read from Region 1
# ✓ Replication lag check
# ✓ ProxySQL connection pool verification
```

## 📝 Usage

### Connect to Database

**Via ProxySQL (Recommended):**

```bash
# US East Coast applications
mysql -h <region1_proxysql_endpoint> -P 3306 -u admin -p

# US West Coast applications  
mysql -h <region2_proxysql_endpoint> -P 3306 -u admin -p

# Get endpoints from Terraform
terraform output region1_proxysql_endpoint
terraform output region2_proxysql_endpoint
```

**Direct RDS Connection (for debugging):**

```bash
# Region 1 instances
mysql -h $(terraform output -raw region1_rds_address_a) -u admin -p
mysql -h $(terraform output -raw region1_rds_address_b) -u admin -p
mysql -h $(terraform output -raw region1_rds_address_c) -u admin -p

# Region 2 instances
mysql -h $(terraform output -raw region2_rds_address_a) -u admin -p
mysql -h $(terraform output -raw region2_rds_address_b) -u admin -p
mysql -h $(terraform output -raw region2_rds_address_c) -u admin -p
```

### Application Configuration

**Connection Strings:**

```python
# Python example with failover
import mysql.connector

# Primary endpoint (Region 1)
PRIMARY_HOST = "3.128.78.222"  # ProxySQL Region 1

# Failover endpoint (Region 2)
FAILOVER_HOST = "52.33.64.241"  # ProxySQL Region 2

try:
    conn = mysql.connector.connect(
        host=PRIMARY_HOST,
        port=3306,
        user='admin',
        password='your-password',
        database='your_database'
    )
except Exception as e:
    # Failover to Region 2
    conn = mysql.connector.connect(
        host=FAILOVER_HOST,
        port=3306,
        user='admin',
        password='your-password',
        database='your_database'
    )
```

## 🔍 Monitoring

### Check Cluster Health

```bash
# SSH to any RDS instance and run:
mysql -h <rds-endpoint> -u admin -p << 'EOF'
SELECT 
    MEMBER_HOST,
    MEMBER_PORT,
    MEMBER_STATE,
    MEMBER_ROLE,
    MEMBER_VERSION
FROM performance_schema.replication_group_members
ORDER BY MEMBER_HOST;
EOF

# Expected output: All 6 members show MEMBER_STATE='ONLINE'
```

### Check Replication Lag

```sql
SELECT 
    MEMBER_HOST,
    COUNT_TRANSACTIONS_IN_QUEUE,
    COUNT_TRANSACTIONS_CHECKED,
    COUNT_CONFLICTS_DETECTED
FROM performance_schema.replication_group_member_stats;
```

### ProxySQL Monitoring

```bash
# Connect to ProxySQL admin interface
mysql -h <proxysql-ip> -P 6032 -u stats -pstats

# Check backend server status
SELECT * FROM stats_mysql_connection_pool;

# Check query distribution
SELECT * FROM stats_mysql_query_digest 
ORDER BY sum_time DESC LIMIT 10;
```

## 🧪 Testing

### Manual Testing

```sql
-- Write to Region 1
USE test_replication;
INSERT INTO test_table (instance, data) 
VALUES ('manual-test', 'Testing replication');

-- Verify on Region 2 (should appear within 1-2 seconds)
SELECT * FROM test_table ORDER BY created_at DESC LIMIT 5;
```

### Automated Test Suite

```bash
# Run full test suite
./scripts/test_replication.sh

# Tests include:
# - Cluster membership verification
# - Bidirectional write/read tests
# - Replication lag monitoring
# - ProxySQL health checks
```

## 🛠️ Maintenance

### Adding More Instances

You can add up to 9 instances total (AWS RDS Group Replication limit).

1. Add instance module to `region1.tf` or `region2.tf`
2. Run `terraform apply`
3. Join new instance to cluster using setup script

### Upgrading MySQL Version

```bash
# Update version in terraform.tfvars
db_engine_version = "8.0.40"

# Apply changes (instances will upgrade one at a time)
terraform apply

# Instances remain in read-only mode during upgrade
# They automatically rejoin the cluster after upgrade
```

### Backup and Recovery

**Automated Backups:**
- Retention: 7 days (configurable in `terraform.tfvars`)
- Backup window: 03:00-04:00 UTC (configurable)

**Manual Snapshot:**

```bash
aws rds create-db-snapshot \
  --db-instance-identifier mysql-active-us-east-2-a \
  --db-snapshot-identifier manual-snapshot-$(date +%Y%m%d) \
  --region us-east-2
```

**Point-in-Time Recovery:**

```bash
aws rds restore-db-instance-to-point-in-time \
  --source-db-instance-identifier mysql-active-us-east-2-a \
  --target-db-instance-identifier mysql-active-us-east-2-restored \
  --restore-time 2025-10-19T12:00:00Z \
  --region us-east-2
```

## 🔐 Security Best Practices

### Production Checklist

- [ ] Change all default passwords in `terraform.tfvars`
- [ ] Set `db_publicly_accessible = false`
- [ ] Restrict `allowed_cidr_blocks` to your VPN/bastion
- [ ] Enable `deletion_protection = true`
- [ ] Set `skip_final_snapshot = false`
- [ ] Enable AWS CloudWatch alarms
- [ ] Configure VPC Flow Logs
- [ ] Use AWS Secrets Manager for passwords
- [ ] Enable RDS Enhanced Monitoring
- [ ] Configure SSL/TLS for all connections
- [ ] Regular security patches (auto minor version upgrade)

### Network Security

```
Public Internet
       ↓
  [Security Groups] ← Restrict to specific IPs
       ↓
  ProxySQL (Public Subnet)
       ↓
  [Security Groups] ← Only ProxySQL can access
       ↓
  RDS Instances (Private Subnets)
```

## 🗑️ Cleanup

### Full Cleanup (Destroy All Resources)

```bash
# Run cleanup script (interactive prompts)
./scripts/cleanup.sh

# You'll be asked:
# 1. Confirm deletion (type 'yes')
# 2. Confirm again (type 'DELETE')
# 3. Whether to create final snapshots

# Expected duration: ~10-15 minutes
# All resources will be destroyed
# Estimated cost savings: $450/month
```

### Manual Cleanup

```bash
# Alternative: Direct Terraform destroy
terraform destroy

# Confirm when prompted
```

## 📚 Project Structure

```
mysql-active-active-6instances-multiregion/
├── README.md
├── main.tf                    # Main Terraform configuration
├── variables.tf               # Variable definitions
├── outputs.tf                 # Output values
├── terraform.tfvars          # Your customized values
├── providers.tf              # AWS provider configuration
├── locals.tf                 # Local values
├── region1.tf                # Region 1 (us-east-2) resources
├── region2.tf                # Region 2 (us-west-2) resources
├── peering.tf                # VPC peering configuration
│
├── modules/
│   ├── vpc/                  # VPC module
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── rds/                  # RDS module
│   │   ├── main.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── proxysql/             # ProxySQL module
│       ├── main.tf
│       ├── variables.tf
│       ├── outputs.tf
│       └── templates/
│           └── proxysql_userdata.sh.tpl
│
└── scripts/
    ├── setup_replication.sh  # Initial Group Replication setup
    ├── test_replication.sh   # Comprehensive test suite
    └── cleanup.sh            # Safe resource cleanup
```

## 🐛 Troubleshooting

### Issue: Instance Not Joining Cluster

```sql
-- Check Group Replication status
SELECT * FROM performance_schema.replication_group_members;

-- Check for errors
SHOW VARIABLES LIKE 'group_replication%';

-- Verify GTID mode
SHOW VARIABLES LIKE 'gtid_mode';
```

**Solution:** Ensure all parameter groups have identical settings.

### Issue: ProxySQL Not Routing Queries

```bash
# Check ProxySQL status
systemctl status proxysql

# Check backend connections
mysql -h 127.0.0.1 -P 6032 -u stats -pstats \
  -e "SELECT * FROM stats_mysql_connection_pool;"

# Restart ProxySQL
sudo systemctl restart proxysql
```

### Issue: High Replication Lag

```sql
-- Check transaction queue
SELECT 
    MEMBER_HOST,
    COUNT_TRANSACTIONS_IN_QUEUE 
FROM performance_schema.replication_group_member_stats
WHERE COUNT_TRANSACTIONS_IN_QUEUE > 100;
```

**Solution:** 
- Check network latency between regions
- Review slow queries
- Consider upgrading instance class

### Issue: Terraform Apply Fails

```bash
# Common fixes:

# 1. Refresh state
terraform refresh

# 2. Re-initialize
rm -rf .terraform
terraform init

# 3. Target specific resources
terraform apply -target=module.rds_region1_a
```

## 📖 Additional Resources

- [AWS RDS MySQL Group Replication Documentation](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/mysql-active-active-clusters.html)
- [MySQL Group Replication Documentation](https://dev.mysql.com/doc/refman/8.0/en/group-replication.html)
- [ProxySQL Documentation](https://proxysql.com/documentation/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## 🤝 Contributing

Contributions welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Submit a pull request

## 📄 License

This project is licensed under the MIT License.

## ⚠️ Disclaimer

This is a reference architecture. Please review and test thoroughly before using in production. Always follow your organization's security and compliance requirements.

---

**Built with ❤️ for high-availability MySQL deployments**

For questions or issues, please open a GitHub issue.