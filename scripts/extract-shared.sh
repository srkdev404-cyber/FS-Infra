#!/bin/bash

set -e

REGION="us-east-1"
OUTPUT_DIR="outputs"
OUTPUT="$OUTPUT_DIR/shared-table.txt"

mkdir -p "$OUTPUT_DIR"

echo "================================================" > "$OUTPUT"
echo "SHARED RESOURCE DISCOVERY (SAFE TABLE FORMAT)" >> "$OUTPUT"
echo "Generated: $(date)" >> "$OUTPUT"
echo "================================================" >> "$OUTPUT"

# Generic safe runner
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

# ========================
# LOAD BALANCERS
# ========================
run_if_data_exists "Load Balancers" \
"aws elbv2 describe-load-balancers --region $REGION --query 'LoadBalancers[*].LoadBalancerArn'" \
"aws elbv2 describe-load-balancers --region $REGION --query 'LoadBalancers[*].{Name:LoadBalancerName,DNS:DNSName,Scheme:Scheme,Type:Type}' --output table"

# ========================
# TARGET GROUPS
# ========================
run_if_data_exists "Target Groups" \
"aws elbv2 describe-target-groups --region $REGION --query 'TargetGroups[*].TargetGroupArn'" \
"aws elbv2 describe-target-groups --region $REGION --query 'TargetGroups[*].{Name:TargetGroupName,Port:Port,Protocol:Protocol,VPC:VpcId}' --output table"

# ========================
# ALB LISTENERS (SAFE LOOP)
# ========================
echo "Checking ALB Listeners..."

ALBS=$(aws elbv2 describe-load-balancers --region $REGION \
  --query 'LoadBalancers[*].LoadBalancerArn' --output text 2>/dev/null || echo "")

if [ -z "$ALBS" ]; then
  echo "Skipping ALB Listeners (no data)"
else
  echo "" >> "$OUTPUT"
  echo "=== ALB LISTENERS ===" >> "$OUTPUT"

  for alb_arn in $ALBS; do
    aws elbv2 describe-listeners --region $REGION --load-balancer-arn "$alb_arn" \
      --query 'Listeners[*].{Port:Port,Protocol:Protocol}' \
      --output table >> "$OUTPUT"
  done
fi

# ========================
# IAM ROLES (FIXED QUERY)
# ========================
run_if_data_exists "IAM Roles (Project Only)" \
"aws iam list-roles --query 'Roles[*].RoleName'" \
"aws iam list-roles --query \"Roles[?!contains(RoleName,'aws-service-role') && !contains(RoleName,'AWSReserved')].{Name:RoleName,ARN:Arn}\" --output table"

# ========================
# ECR
# ========================
run_if_data_exists "ECR Repositories" \
"aws ecr describe-repositories --region $REGION --query 'repositories[*].repositoryName'" \
"aws ecr describe-repositories --region $REGION --query 'repositories[*].{Name:repositoryName,URI:repositoryUri}' --output table"

# ========================
# S3
# ========================
run_if_data_exists "S3 Buckets" \
"aws s3api list-buckets --query 'Buckets[*].Name'" \
"aws s3api list-buckets --query 'Buckets[*].{Name:Name,Created:CreationDate}' --output table"

# ========================
# ECS CLUSTERS
# ========================
echo "Checking ECS Clusters..."

CLUSTERS=$(aws ecs list-clusters --region $REGION \
  --query 'clusterArns' --output text 2>/dev/null || echo "")

if [ -z "$CLUSTERS" ]; then
  echo "Skipping ECS Clusters (no data)"
else
  echo "" >> "$OUTPUT"
  echo "=== ECS CLUSTERS ===" >> "$OUTPUT"

  for cluster in $CLUSTERS; do
    echo "Cluster: $cluster" >> "$OUTPUT"
  done
fi

# ========================
# ECS SERVICES
# ========================
echo "Checking ECS Services..."

if [ -z "$CLUSTERS" ]; then
  echo "Skipping ECS Services (no clusters)"
else
  echo "" >> "$OUTPUT"
  echo "=== ECS SERVICES ===" >> "$OUTPUT"

  for cluster in $CLUSTERS; do
    SERVICES=$(aws ecs list-services --region $REGION --cluster "$cluster" \
      --query 'serviceArns' --output text 2>/dev/null || echo "")

    if [ -n "$SERVICES" ]; then
      echo "Cluster: $cluster" >> "$OUTPUT"
      for svc in $SERVICES; do
        echo "  - $svc" >> "$OUTPUT"
      done
    fi
  done
fi

# ========================
# RDS
# ========================
run_if_data_exists "RDS Instances" \
"aws rds describe-db-instances --region $REGION --query 'DBInstances[*].DBInstanceIdentifier'" \
"aws rds describe-db-instances --region $REGION --query 'DBInstances[*].{ID:DBInstanceIdentifier,Engine:Engine,Status:DBInstanceStatus}' --output table"

# ========================
# DynamoDB
# ========================
run_if_data_exists "DynamoDB Tables" \
"aws dynamodb list-tables --region $REGION --query 'TableNames'" \
"aws dynamodb list-tables --region $REGION --output table"

echo ""
echo "✅ Shared resource discovery complete"
echo "📁 Output file: $OUTPUT"
echo ""

cat "$OUTPUT"
