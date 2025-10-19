#!/bin/bash

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${RED}========================================${NC}"
echo -e "${RED}MySQL Active-Active Cleanup Script${NC}"
echo -e "${RED}6 Instances + ProxySQL${NC}"
echo -e "${RED}========================================${NC}\n"

echo -e "${YELLOW}⚠️  WARNING: This will destroy ALL resources!${NC}\n"
echo "This includes:"
echo "  - 6 RDS instances (3 in us-east-2, 3 in us-west-2)"
echo "  - 2 ProxySQL EC2 instances (1 per region)"
echo "  - All VPC resources (subnets, route tables, security groups)"
echo "  - VPC peering connection"
echo "  - IAM roles for ProxySQL"
echo "  - ALL DATA (no final snapshots by default)"
echo ""

read -p "Are you absolutely sure you want to continue? (type 'yes' to confirm): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo -e "${GREEN}Cleanup cancelled${NC}"
    exit 0
fi

echo ""
read -p "Type 'DELETE' in all caps to proceed: " CONFIRM2

if [ "$CONFIRM2" != "DELETE" ]; then
    echo -e "${GREEN}Cleanup cancelled${NC}"
    exit 0
fi

echo ""
echo -e "${YELLOW}Starting cleanup...${NC}\n"

# Check if in scripts directory
if [ -d "../modules" ]; then
    cd ..
fi

# Optional: Create final snapshots
read -p "Do you want to create final snapshots before deletion? (y/n): " SNAPSHOT

if [ "$SNAPSHOT" = "y" ] || [ "$SNAPSHOT" = "Y" ]; then
    echo -e "${YELLOW}Updating configuration to enable final snapshots...${NC}"
    
    # Temporarily set skip_final_snapshot to false
    if [ -f "terraform.tfvars" ]; then
        sed -i.bak 's/skip_final_snapshot *= *true/skip_final_snapshot = false/' terraform.tfvars
        terraform apply -auto-approve
        echo -e "${GREEN}✓ Configuration updated${NC}\n"
    fi
fi

# Show current resources
echo -e "${YELLOW}Current resources to be destroyed:${NC}"
echo ""
terraform state list | grep -E "(rds|proxysql|vpc)" | head -20
echo "... and more"
echo ""

read -p "Press Enter to start destruction..."

# Run terraform destroy
echo -e "${YELLOW}Running terraform destroy...${NC}\n"
echo "This will take approximately 10-15 minutes..."
echo ""

terraform destroy

if [ $? -eq 0 ]; then
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}✓ Cleanup Complete!${NC}"
    echo -e "${GREEN}========================================${NC}\n"
    
    echo "All resources have been destroyed:"
    echo "  ✓ 6 RDS instances deleted"
    echo "  ✓ 2 ProxySQL EC2 instances terminated"
    echo "  ✓ VPCs removed (both regions)"
    echo "  ✓ VPC peering terminated"
    echo "  ✓ Security groups deleted"
    echo "  ✓ IAM roles removed"
    echo "  ✓ All networking cleaned up"
    echo ""
    
    if [ "$SNAPSHOT" = "y" ] || [ "$SNAPSHOT" = "Y" ]; then
        echo -e "${BLUE}Final snapshots created in us-east-2:${NC}"
        aws rds describe-db-snapshots \
          --region us-east-2 \
          --query 'DBSnapshots[?contains(DBSnapshotIdentifier, `mysql-active`)].{ID:DBSnapshotIdentifier,Created:SnapshotCreateTime,Status:Status}' \
          --output table
        
        echo ""
        echo -e "${BLUE}Final snapshots created in us-west-2:${NC}"
        aws rds describe-db-snapshots \
          --region us-west-2 \
          --query 'DBSnapshots[?contains(DBSnapshotIdentifier, `mysql-active`)].{ID:DBSnapshotIdentifier,Created:SnapshotCreateTime,Status:Status}' \
          --output table
    fi
    
    # Restore terraform.tfvars if we modified it
    if [ -f "terraform.tfvars.bak" ]; then
        mv terraform.tfvars.bak terraform.tfvars
        echo ""
        echo -e "${GREEN}✓ Restored terraform.tfvars${NC}"
    fi
    
    # Clean up SSH known_hosts entries
    echo ""
    echo -e "${YELLOW}Cleaning up SSH known_hosts...${NC}"
    if [ -f ~/.ssh/known_hosts ]; then
        # Remove old ProxySQL IPs
        sed -i.bak '/^3\.128\.78\.222/d; /^52\.33\.64\.241/d; /^18\.218\.171\.57/d; /^34\.209\.242\.140/d' ~/.ssh/known_hosts 2>/dev/null || true
        echo -e "${GREEN}✓ SSH known_hosts cleaned${NC}"
    fi
    
    echo ""
    echo -e "${BLUE}Monthly cost savings: ~$450/month${NC}"
    echo ""
    
else
    echo ""
    echo -e "${RED}========================================${NC}"
    echo -e "${RED}✗ Cleanup Failed${NC}"
    echo -e "${RED}========================================${NC}\n"
    
    echo "Some resources may not have been deleted."
    echo "You may need to manually delete resources in AWS Console."
    echo ""
    echo "Common issues:"
    echo "  - RDS deletion protection enabled"
    echo "  - VPC dependencies still exist"
    echo "  - EC2 instances stuck terminating"
    echo ""
    echo "To retry:"
    echo "  terraform destroy"
    echo ""
    echo "To force delete specific resources:"
    echo "  aws rds delete-db-instance --db-instance-identifier <name> --skip-final-snapshot --region <region>"
    
    # Restore terraform.tfvars if we modified it
    if [ -f "terraform.tfvars.bak" ]; then
        mv terraform.tfvars.bak terraform.tfvars
    fi
    
    exit 1
fi