#!/bin/bash

set -e

REGION="us-east-1"
OUTPUT_DIR="outputs"
OUTPUT="$OUTPUT_DIR/network-ids.txt"

# Create output directory if not exists
mkdir -p "$OUTPUT_DIR"

echo "================================================" > "$OUTPUT"
echo "NETWORK RESOURCE DISCOVERY" >> "$OUTPUT"
echo "Generated: $(date)" >> "$OUTPUT"
echo "================================================" >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== VPCs ===" >> "$OUTPUT"
aws ec2 describe-vpcs --region "$REGION" --query 'Vpcs[*].{VpcId:VpcId,CIDR:CidrBlock,Name:Tags[?Key==`Name`].Value|[0],State:State}' --output table >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== SUBNETS ===" >> "$OUTPUT"
aws ec2 describe-subnets --region "$REGION" --query 'Subnets[*].{SubnetId:SubnetId,VpcId:VpcId,CIDR:CidrBlock,AZ:AvailabilityZone,Public:MapPublicIpOnLaunch,Name:Tags[?Key==`Name`].Value|[0]}' --output table >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== INTERNET GATEWAYS ===" >> "$OUTPUT"
aws ec2 describe-internet-gateways --region "$REGION" --query 'InternetGateways[*].{IGWId:InternetGatewayId,VpcId:Attachments[0].VpcId,State:Attachments[0].State}' --output table >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== ROUTE TABLES ===" >> "$OUTPUT"
aws ec2 describe-route-tables --region "$REGION" --query 'RouteTables[*].{RTId:RouteTableId,VpcId:VpcId,Name:Tags[?Key==`Name`].Value|[0]}' --output table >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== ROUTE TABLE ASSOCIATIONS ===" >> "$OUTPUT"
aws ec2 describe-route-tables --region "$REGION" --query 'RouteTables[*].Associations[*].{AssocId:RouteTableAssociationId,SubnetId:SubnetId,RTId:RouteTableId}' --output table >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== ELASTIC IPs ===" >> "$OUTPUT"
aws ec2 describe-addresses --region "$REGION" --query 'Addresses[*].{AllocationId:AllocationId,PublicIP:PublicIp,AssocId:AssociationId}' --output table >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== NAT GATEWAYS ===" >> "$OUTPUT"
aws ec2 describe-nat-gateways --region "$REGION" --query 'NatGateways[*].{NatGWId:NatGatewayId,SubnetId:SubnetId,State:State,EipAllocId:NatGatewayAddresses[0].AllocationId}' --output table >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== SECURITY GROUPS ===" >> "$OUTPUT"
aws ec2 describe-security-groups --region "$REGION" --query 'SecurityGroups[?GroupName!=`default`].{SGId:GroupId,Name:GroupName,VpcId:VpcId,Desc:Description}' --output table >> "$OUTPUT"

echo "" >> "$OUTPUT"
echo "=== VPC ENDPOINTS ===" >> "$OUTPUT"
aws ec2 describe-vpc-endpoints --region "$REGION" --query 'VpcEndpoints[*].{EndpointId:VpcEndpointId,Service:ServiceName,VpcId:VpcId,State:State}' --output table >> "$OUTPUT"

echo ""
echo "✅ Discovery complete. Results saved to: $OUTPUT"
echo ""

cat "$OUTPUT"
