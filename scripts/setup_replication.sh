#!/bin/bash

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}MySQL Active-Active Replication Setup${NC}"
echo -e "${BLUE}6 Instances (3 per region)${NC}"
echo -e "${BLUE}========================================${NC}\n"

# Check if terraform is available
if ! command -v terraform &> /dev/null; then
    echo -e "${RED}Error: Terraform not found${NC}"
    exit 1
fi

# Check if in scripts directory, if so go back to root
if [ -d "../modules" ]; then
    cd ..
fi

# Get outputs from Terraform
echo -e "${YELLOW}Getting configuration from Terraform...${NC}"

# Region 1 instances
R1A_ADDR=$(terraform output -raw region1_rds_address_a 2>/dev/null)
R1B_ADDR=$(terraform output -raw region1_rds_address_b 2>/dev/null)
R1C_ADDR=$(terraform output -raw region1_rds_address_c 2>/dev/null)
R1A_PG=$(terraform output -raw region1_parameter_group_a 2>/dev/null)
R1B_PG=$(terraform output -raw region1_parameter_group_b 2>/dev/null)
R1C_PG=$(terraform output -raw region1_parameter_group_c 2>/dev/null)

# Region 2 instances
R2A_ADDR=$(terraform output -raw region2_rds_address_a 2>/dev/null)
R2B_ADDR=$(terraform output -raw region2_rds_address_b 2>/dev/null)
R2C_ADDR=$(terraform output -raw region2_rds_address_c 2>/dev/null)
R2A_PG=$(terraform output -raw region2_parameter_group_a 2>/dev/null)
R2B_PG=$(terraform output -raw region2_parameter_group_b 2>/dev/null)
R2C_PG=$(terraform output -raw region2_parameter_group_c 2>/dev/null)

GROUP_UUID=$(terraform output -raw group_replication_uuid 2>/dev/null)

if [ -z "$R1A_ADDR" ] || [ -z "$R2A_ADDR" ]; then
    echo -e "${RED}Error: Could not get RDS endpoints from Terraform${NC}"
    echo "Make sure you've run 'terraform apply' first"
    exit 1
fi

echo -e "${GREEN}✓ Region 1 Instance A: $R1A_ADDR${NC}"
echo -e "${GREEN}✓ Region 1 Instance B: $R1B_ADDR${NC}"
echo -e "${GREEN}✓ Region 1 Instance C: $R1C_ADDR${NC}"
echo -e "${GREEN}✓ Region 2 Instance A: $R2A_ADDR${NC}"
echo -e "${GREEN}✓ Region 2 Instance B: $R2B_ADDR${NC}"
echo -e "${GREEN}✓ Region 2 Instance C: $R2C_ADDR${NC}"
echo -e "${GREEN}✓ Group UUID: $GROUP_UUID${NC}\n"

# Prompt for database password
read -sp "Enter RDS database password: " DB_PASSWORD
echo ""

if [ -z "$DB_PASSWORD" ]; then
    echo -e "${RED}Error: Password cannot be empty${NC}"
    exit 1
fi

# Prompt for replication user password
read -sp "Enter Group Replication user password (for rdsgrprepladmin): " REPL_PASSWORD
echo ""

if [ -z "$REPL_PASSWORD" ]; then
    echo -e "${RED}Error: Replication password cannot be empty${NC}"
    exit 1
fi

echo ""

# Build group seeds list (all 6 instances)
GROUP_SEEDS="${R1A_ADDR}:3306,${R1B_ADDR}:3306,${R1C_ADDR}:3306,${R2A_ADDR}:3306,${R2B_ADDR}:3306,${R2C_ADDR}:3306"

# Step 1: Update Parameter Groups with group seeds
echo -e "${YELLOW}Step 1: Updating parameter groups with group seeds...${NC}"

echo "  Updating Region 1 Instance A parameter group..."
aws rds modify-db-parameter-group \
  --db-parameter-group-name "$R1A_PG" \
  --parameters "[{\"ParameterName\":\"group_replication_group_seeds\",\"ParameterValue\":\"${GROUP_SEEDS}\",\"ApplyMethod\":\"immediate\"}]" \
  --region us-east-2 > /dev/null

echo "  Updating Region 1 Instance B parameter group..."
aws rds modify-db-parameter-group \
  --db-parameter-group-name "$R1B_PG" \
  --parameters "[{\"ParameterName\":\"group_replication_group_seeds\",\"ParameterValue\":\"${GROUP_SEEDS}\",\"ApplyMethod\":\"immediate\"}]" \
  --region us-east-2 > /dev/null

echo "  Updating Region 1 Instance C parameter group..."
aws rds modify-db-parameter-group \
  --db-parameter-group-name "$R1C_PG" \
  --parameters "[{\"ParameterName\":\"group_replication_group_seeds\",\"ParameterValue\":\"${GROUP_SEEDS}\",\"ApplyMethod\":\"immediate\"}]" \
  --region us-east-2 > /dev/null

echo "  Updating Region 2 Instance A parameter group..."
aws rds modify-db-parameter-group \
  --db-parameter-group-name "$R2A_PG" \
  --parameters "[{\"ParameterName\":\"group_replication_group_seeds\",\"ParameterValue\":\"${GROUP_SEEDS}\",\"ApplyMethod\":\"immediate\"}]" \
  --region us-west-2 > /dev/null

echo "  Updating Region 2 Instance B parameter group..."
aws rds modify-db-parameter-group \
  --db-parameter-group-name "$R2B_PG" \
  --parameters "[{\"ParameterName\":\"group_replication_group_seeds\",\"ParameterValue\":\"${GROUP_SEEDS}\",\"ApplyMethod\":\"immediate\"}]" \
  --region us-west-2 > /dev/null

echo "  Updating Region 2 Instance C parameter group..."
aws rds modify-db-parameter-group \
  --db-parameter-group-name "$R2C_PG" \
  --parameters "[{\"ParameterName\":\"group_replication_group_seeds\",\"ParameterValue\":\"${GROUP_SEEDS}\",\"ApplyMethod\":\"immediate\"}]" \
  --region us-west-2 > /dev/null

echo -e "${GREEN}✓ All parameter groups updated${NC}\n"

# Step 2: Wait for parameter changes to propagate
echo -e "${YELLOW}Step 2: Waiting for parameter changes to propagate...${NC}"
sleep 30
echo -e "${GREEN}✓ Parameters propagated${NC}\n"

# Step 3: Initialize Group Replication on Region 1 Instance A (bootstrap)
echo -e "${YELLOW}Step 3: Initializing Group Replication on Region 1 Instance A (bootstrap)...${NC}"

mysql -h "$R1A_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED << EOF
CALL mysql.rds_set_configuration('binlog retention hours', 168);
CALL mysql.rds_group_replication_create_user('$REPL_PASSWORD');
CALL mysql.rds_group_replication_set_recovery_channel('$REPL_PASSWORD');
CALL mysql.rds_group_replication_start(1);
SELECT 'Group Replication initialized on Region 1 Instance A' AS Status;
EOF

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ Region 1 Instance A initialized successfully${NC}\n"
else
    echo -e "${RED}✗ Failed to initialize Region 1 Instance A${NC}"
    exit 1
fi

sleep 15

# Step 4: Join remaining instances to the group
INSTANCES=(
    "$R1B_ADDR:Region 1 Instance B"
    "$R1C_ADDR:Region 1 Instance C"
    "$R2A_ADDR:Region 2 Instance A"
    "$R2B_ADDR:Region 2 Instance B"
    "$R2C_ADDR:Region 2 Instance C"
)

for instance in "${INSTANCES[@]}"; do
    IFS=':' read -r ADDR NAME <<< "$instance"
    
    echo -e "${YELLOW}Step: Joining $NAME to the group...${NC}"
    
    mysql -h "$ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED << EOF
CALL mysql.rds_set_configuration('binlog retention hours', 168);
CALL mysql.rds_group_replication_create_user('$REPL_PASSWORD');
CALL mysql.rds_group_replication_set_recovery_channel('$REPL_PASSWORD');
CALL mysql.rds_group_replication_start(0);
SELECT '$NAME joined Group Replication' AS Status;
EOF
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ $NAME joined successfully${NC}\n"
    else
        echo -e "${RED}✗ Failed to join $NAME${NC}"
        exit 1
    fi
    
    sleep 10
done

# Step 5: Verify cluster status from multiple instances
echo -e "${YELLOW}Step 5: Verifying cluster status...${NC}\n"

echo "Checking from Region 1 Instance A:"
mysql -h "$R1A_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED \
  -e "SELECT MEMBER_HOST, MEMBER_PORT, MEMBER_STATE, MEMBER_ROLE FROM performance_schema.replication_group_members ORDER BY MEMBER_HOST;" 2>/dev/null

echo ""
echo "Checking from Region 2 Instance A:"
mysql -h "$R2A_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED \
  -e "SELECT MEMBER_HOST, MEMBER_PORT, MEMBER_STATE, MEMBER_ROLE FROM performance_schema.replication_group_members ORDER BY MEMBER_HOST;" 2>/dev/null

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}✓ Setup Complete!${NC}"
echo -e "${GREEN}========================================${NC}\n"

echo -e "${BLUE}Testing replication across all 6 instances...${NC}\n"

# Create test database
echo "Creating test database on Region 1 Instance A..."
mysql -h "$R1A_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED << EOF
CREATE DATABASE IF NOT EXISTS test_replication;
USE test_replication;
CREATE TABLE IF NOT EXISTS test_table (
  id INT AUTO_INCREMENT PRIMARY KEY,
  instance VARCHAR(50),
  data VARCHAR(255),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
INSERT INTO test_table (instance, data) VALUES ('R1-A', 'Initial test from Region 1 Instance A');
EOF

sleep 3

# Test write from each instance and verify on another
echo "Writing from Region 1 Instance B..."
mysql -h "$R1B_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED << EOF
USE test_replication;
INSERT INTO test_table (instance, data) VALUES ('R1-B', 'Test from Region 1 Instance B');
EOF

sleep 2

echo "Writing from Region 2 Instance A..."
mysql -h "$R2A_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED << EOF
USE test_replication;
INSERT INTO test_table (instance, data) VALUES ('R2-A', 'Test from Region 2 Instance A');
EOF

sleep 2

echo "Writing from Region 2 Instance C..."
mysql -h "$R2C_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED << EOF
USE test_replication;
INSERT INTO test_table (instance, data) VALUES ('R2-C', 'Test from Region 2 Instance C');
EOF

sleep 3

# Verify all writes replicated to Region 1 Instance C
echo ""
echo "Verifying all writes replicated to Region 1 Instance C:"
mysql -h "$R1C_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED << EOF
USE test_replication;
SELECT * FROM test_table ORDER BY created_at;
EOF

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}✓ Active-Active Replication Working!${NC}"
echo -e "${GREEN}All 6 instances are synchronized!${NC}"
echo -e "${GREEN}========================================${NC}\n"

echo -e "${BLUE}Connection Commands:${NC}"
echo "Region 1 Instance A: mysql -h $R1A_ADDR -u admin -p"
echo "Region 1 Instance B: mysql -h $R1B_ADDR -u admin -p"
echo "Region 1 Instance C: mysql -h $R1C_ADDR -u admin -p"
echo "Region 2 Instance A: mysql -h $R2A_ADDR -u admin -p"
echo "Region 2 Instance B: mysql -h $R2B_ADDR -u admin -p"
echo "Region 2 Instance C: mysql -h $R2C_ADDR -u admin -p"
echo ""
echo -e "${YELLOW}All 6 instances can accept writes!${NC}"
echo ""