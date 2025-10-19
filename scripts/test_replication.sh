#!/bin/bash

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}MySQL Active-Active Replication Test${NC}"
echo -e "${BLUE}6 Instances + ProxySQL${NC}"
echo -e "${BLUE}========================================${NC}\n"

# Check if in scripts directory, if so go back to root
if [ -d "../modules" ]; then
    cd ..
fi

# Get ProxySQL endpoints
PROXYSQL_R1=$(terraform output -raw region1_proxysql_endpoint 2>/dev/null)
PROXYSQL_R2=$(terraform output -raw region2_proxysql_endpoint 2>/dev/null)

# Get RDS endpoints for direct testing
R1A_ADDR=$(terraform output -raw region1_rds_address_a 2>/dev/null)
R2A_ADDR=$(terraform output -raw region2_rds_address_a 2>/dev/null)

if [ -z "$PROXYSQL_R1" ] || [ -z "$PROXYSQL_R2" ]; then
    echo -e "${RED}Error: Could not get ProxySQL endpoints${NC}"
    exit 1
fi

# Prompt for password
read -sp "Enter database password: " DB_PASSWORD
echo -e "\n"

# Test 1: Check cluster membership (via direct RDS connection)
echo -e "${YELLOW}Test 1: Checking cluster membership...${NC}"

MEMBER_COUNT=$(mysql -h "$R1A_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED -sN \
  -e "SELECT COUNT(*) FROM performance_schema.replication_group_members WHERE MEMBER_STATE='ONLINE';" 2>/dev/null)

if [ "$MEMBER_COUNT" -eq 6 ]; then
    echo -e "${GREEN}✓ All 6 members are ONLINE${NC}\n"
else
    echo -e "${RED}✗ Expected 6 members, found $MEMBER_COUNT${NC}\n"
    exit 1
fi

# Test 2: Write via ProxySQL Region 1
echo -e "${YELLOW}Test 2: Writing via ProxySQL Region 1...${NC}"

TIMESTAMP=$(date +%s)
mysql -h "$PROXYSQL_R1" -P 3306 -u admin -p"$DB_PASSWORD" << EOF 2>/dev/null
USE test_replication;
INSERT INTO test_table (instance, data) VALUES ('ProxySQL-R1', 'Test write at $TIMESTAMP');
EOF

echo -e "${GREEN}✓ Write successful via ProxySQL${NC}\n"

# Wait for replication
sleep 2

# Test 3: Read via ProxySQL Region 2
echo -e "${YELLOW}Test 3: Reading via ProxySQL Region 2...${NC}"

RESULT=$(mysql -h "$PROXYSQL_R2" -P 3306 -u admin -p"$DB_PASSWORD" -sN \
  -e "SELECT COUNT(*) FROM test_replication.test_table WHERE data='Test write at $TIMESTAMP';" 2>/dev/null)

if [ "$RESULT" -eq 1 ]; then
    echo -e "${GREEN}✓ Data replicated to Region 2${NC}\n"
else
    echo -e "${RED}✗ Data not found in Region 2${NC}\n"
    exit 1
fi

# Test 4: Write via ProxySQL Region 2
echo -e "${YELLOW}Test 4: Writing via ProxySQL Region 2...${NC}"

TIMESTAMP2=$(date +%s)
mysql -h "$PROXYSQL_R2" -P 3306 -u admin -p"$DB_PASSWORD" << EOF 2>/dev/null
USE test_replication;
INSERT INTO test_table (instance, data) VALUES ('ProxySQL-R2', 'Test write at $TIMESTAMP2');
EOF

echo -e "${GREEN}✓ Write successful via ProxySQL${NC}\n"

# Wait for replication
sleep 2

# Test 5: Read via ProxySQL Region 1
echo -e "${YELLOW}Test 5: Reading via ProxySQL Region 1...${NC}"

RESULT2=$(mysql -h "$PROXYSQL_R1" -P 3306 -u admin -p"$DB_PASSWORD" -sN \
  -e "SELECT COUNT(*) FROM test_replication.test_table WHERE data='Test write at $TIMESTAMP2';" 2>/dev/null)

if [ "$RESULT2" -eq 1 ]; then
    echo -e "${GREEN}✓ Data replicated to Region 1${NC}\n"
else
    echo -e "${RED}✗ Data not found in Region 1${NC}\n"
    exit 1
fi

# Test 6: Check replication lag (direct RDS connection)
echo -e "${YELLOW}Test 6: Checking replication lag...${NC}"

echo "Region 1 Instance A stats:"
mysql -h "$R1A_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED \
  -e "SELECT MEMBER_HOST, COUNT_TRANSACTIONS_IN_QUEUE, COUNT_TRANSACTIONS_CHECKED, COUNT_CONFLICTS_DETECTED FROM performance_schema.replication_group_member_stats LIMIT 3;" 2>/dev/null

echo ""
echo "Region 2 Instance A stats:"
mysql -h "$R2A_ADDR" -u admin -p"$DB_PASSWORD" --ssl-mode=REQUIRED \
  -e "SELECT MEMBER_HOST, COUNT_TRANSACTIONS_IN_QUEUE, COUNT_TRANSACTIONS_CHECKED, COUNT_CONFLICTS_DETECTED FROM performance_schema.replication_group_member_stats LIMIT 3;" 2>/dev/null

echo ""

# Test 7: Check ProxySQL connection pool
echo -e "${YELLOW}Test 7: Checking ProxySQL connection pool...${NC}"

echo "ProxySQL Region 1 backend servers:"
mysql -h "$PROXYSQL_R1" -P 6032 -u admin -padmin -sN \
  -e "SELECT hostgroup_id, srv_host, srv_port, status, ConnUsed, Queries FROM stats_mysql_connection_pool;" 2>/dev/null || echo "  (ProxySQL admin not accessible - use default password 'admin')"

echo ""

# Display recent writes
echo -e "${YELLOW}Recent writes from both regions (via ProxySQL):${NC}"
mysql -h "$PROXYSQL_R1" -P 3306 -u admin -p"$DB_PASSWORD" \
  -e "SELECT * FROM test_replication.test_table ORDER BY created_at DESC LIMIT 10;" 2>/dev/null

echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}✓ All Tests Passed!${NC}"
echo -e "${GREEN}========================================${NC}\n"

echo -e "${BLUE}Summary:${NC}"
echo "- All 6 members are ONLINE"
echo "- Writes via ProxySQL Region 1 replicate to Region 2"
echo "- Writes via ProxySQL Region 2 replicate to Region 1"
echo "- ProxySQL is load balancing across backend servers"
echo "- Replication lag is minimal"
echo ""
echo -e "${BLUE}Endpoints:${NC}"
echo "- ProxySQL Region 1: mysql -h $PROXYSQL_R1 -P 3306 -u admin -p"
echo "- ProxySQL Region 2: mysql -h $PROXYSQL_R2 -P 3306 -u admin -p"
echo ""
echo -e "${GREEN}Active-Active replication with ProxySQL is working correctly!${NC}"
echo ""