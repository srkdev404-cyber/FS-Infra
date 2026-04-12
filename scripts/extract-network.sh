#!/bin/bash

set -e

REGION="us-east-1"
OUTPUT_DIR="outputs"
OUTPUT="$OUTPUT_DIR/network-table.txt"

mkdir -p "$OUTPUT_DIR"

echo "================================================" > "$OUTPUT"
echo "NETWORK RESOURCE DISCOVERY (SAFE TABLE FORMAT)" >> "$OUTPUT"
echo "Generated: $(date)" >> "$OUTPUT"
echo "================================================" >> "$OUTPUT"

run_if_data_exists() {
  TITLE=$1
  CMD_JSON=$2
  CMD_TABLE=$3

  echo "Checking $TITLE..."

  DATA=$(eval "$CMD_JSON" 2>/dev/null || echo "")

  if [ "$DATA" = "[]" ] || [ "$DATA" = "{}" ] || [ -z "$DATA" ]; then
    echo "Skipping $TITLE (no data)"
  else
    echo "" >> "$OUTPUT"
    echo "=== $TITLE ===" >> "$OUTPUT"
    eval "$CMD_TABLE" >> "$OUTPUT"
  fi
}

# VPCs
run_if_data_exists "VPCs" \
"aws ec2 describe-vpcs --region $REGION --query 'Vpcs[*].VpcId'" \
"aws ec2 describe-vpcs --region $REGION --query 'Vpcs[*].{VpcId:VpcId,CIDR:CidrBlock,State:State}' --output table"

# Subnets
run_if_data_exists "Subnets" \
"aws ec2 describe-subnets --region $REGION --query 'Subnets[*].SubnetId'" \
"aws ec2 describe-subnets --region $REGION --query 'Subnets[*].{SubnetId:SubnetId,VpcId:VpcId,CIDR:CidrBlock,AZ:AvailabilityZone,Public:MapPublicIpOnLaunch}' --output table"

# Internet Gateways
run_if_data_exists "Internet Gateways" \
"aws ec2 describe-internet-gateways --region $REGION --query 'InternetGateways[*].InternetGatewayId'" \
"aws ec2 describe-internet-gateways --region $REGION --query 'InternetGateways[*].{IGWId:InternetGatewayId,VpcId:Attachments[0].VpcId,State:Attachments[0].State}' --output table"

# Route Tables
run_if_data_exists "Route Tables" \
"aws ec2 describe-route-tables --region $REGION --query 'RouteTables[*].RouteTableId'" \
"aws ec2 describe-route-tables --region $REGION --query 'RouteTables[*].{RTId:RouteTableId,VpcId:VpcId}' --output table"

# ✅ FIXED ASSOCIATIONS (Flattened)
echo "Checking Route Table Associations..."

ASSOC_DATA=$(aws ec2 describe-route-tables --region $REGION \
  --query 'RouteTables[].Associations[].RouteTableAssociationId' \
  --output json 2>/dev/null || echo "")

if [ "$ASSOC_DATA" = "[]" ] || [ -z "$ASSOC_DATA" ]; then
  echo "Skipping Route Table Associations (no data)"
else
  echo "" >> "$OUTPUT"
  echo "=== Route Table Associations ===" >> "$OUTPUT"

  aws ec2 describe-route-tables --region $REGION \
    --query 'RouteTables[].Associations[].{AssocId:RouteTableAssociationId,SubnetId:SubnetId}' \
    --output table >> "$OUTPUT"
fi

# Elastic IPs
run_if_data_exists "Elastic IPs" \
"aws ec2 describe-addresses --region $REGION --query 'Addresses[*].AllocationId'" \
"aws ec2 describe-addresses --region $REGION --query 'Addresses[*].{AllocationId:AllocationId,PublicIP:PublicIp}' --output table"

# NAT Gateways
run_if_data_exists "NAT Gateways" \
"aws ec2 describe-nat-gateways --region $REGION --query 'NatGateways[*].NatGatewayId'" \
"aws ec2 describe-nat-gateways --region $REGION --query 'NatGateways[*].{NatGWId:NatGatewayId,SubnetId:SubnetId,State:State}' --output table"

# Security Groups (FIXED)
run_if_data_exists "Security Groups" \
"aws ec2 describe-security-groups --region $REGION --query 'SecurityGroups[*].GroupId'" \
"aws ec2 describe-security-groups --region $REGION --query \"SecurityGroups[?GroupName!='default'].{SGId:GroupId,Name:GroupName,VpcId:VpcId}\" --output table"

# VPC Endpoints
run_if_data_exists "VPC Endpoints" \
"aws ec2 describe-vpc-endpoints --region $REGION --query 'VpcEndpoints[*].VpcEndpointId'" \
"aws ec2 describe-vpc-endpoints --region $REGION --query 'VpcEndpoints[*].{EndpointId:VpcEndpointId,Service:ServiceName,State:State}' --output table"

echo ""
echo "✅ Discovery complete. Results saved to: $OUTPUT"
echo ""

cat "$OUTPUT"
