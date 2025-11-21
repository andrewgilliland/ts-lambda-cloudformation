#!/bin/bash

set -e

ENVIRONMENT=${1:-dev}
PROJECT_NAME="ts-lambda-api"
REGION=${AWS_REGION:-us-east-1}
STACK_NAME="${PROJECT_NAME}-${ENVIRONMENT}"

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
echo_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
echo_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Check if environment is valid
if [[ ! "$ENVIRONMENT" =~ ^(dev|staging|prod)$ ]]; then
    echo_error "Invalid environment: $ENVIRONMENT. Must be dev, staging, or prod."
    exit 1
fi

# Check if parameter file exists
PARAM_FILE="parameters/${ENVIRONMENT}.json"
if [[ ! -f "$PARAM_FILE" ]]; then
    echo_error "Parameter file not found: $PARAM_FILE"
    exit 1
fi

# Extract S3 bucket from parameter file
S3_BUCKET=$(cat "$PARAM_FILE" | grep -A 1 '"ParameterKey": "S3Bucket"' | grep '"ParameterValue"' | cut -d'"' -f4)

if [[ -z "$S3_BUCKET" || "$S3_BUCKET" == *"CHANGEME"* ]]; then
    echo_error "S3 bucket not configured in $PARAM_FILE"
    echo "Please update the S3Bucket parameter value in $PARAM_FILE"
    echo "Example: ts-lambda-api-artifacts-${ENVIRONMENT}-us-east-1-123456789012"
    exit 1
fi

echo_info "Starting deployment for environment: $ENVIRONMENT"
echo_info "Region: $REGION"
echo_info "S3 Bucket: $S3_BUCKET"

# Build TypeScript code
echo_info "Building TypeScript code..."
npm run build

if [[ $? -ne 0 ]]; then
    echo_error "TypeScript build failed"
    exit 1
fi

# Create deployment package
echo_info "Creating deployment package..."
cd dist
ZIP_FILE="../${PROJECT_NAME}-${ENVIRONMENT}.zip"
zip -r "$ZIP_FILE" . -x "*.map"
cd ..

if [[ $? -ne 0 ]]; then
    echo_error "Failed to create deployment package"
    exit 1
fi

# Upload to S3
S3_KEY="lambda-deployments/${PROJECT_NAME}-${ENVIRONMENT}.zip"
echo_info "Uploading to S3: s3://${S3_BUCKET}/${S3_KEY}"

aws s3 cp "${PROJECT_NAME}-${ENVIRONMENT}.zip" "s3://${S3_BUCKET}/${S3_KEY}" --region "${REGION}"

if [[ $? -ne 0 ]]; then
    echo_error "Failed to upload to S3. Please check:"
    echo "  1. AWS credentials are configured"
    echo "  2. S3 bucket exists: $S3_BUCKET"
    echo "  3. You have write permissions to the bucket"
    rm -f "${PROJECT_NAME}-${ENVIRONMENT}.zip"
    exit 1
fi

# Deploy CloudFormation stack
echo_info "Deploying CloudFormation stack: $STACK_NAME"

aws cloudformation deploy \
  --template-file infrastructure/template.yaml \
  --stack-name "${STACK_NAME}" \
  --parameter-overrides file://"${PARAM_FILE}" \
  --capabilities CAPABILITY_NAMED_IAM \
  --region "${REGION}" \
  --no-fail-on-empty-changeset

if [[ $? -ne 0 ]]; then
    echo_error "CloudFormation deployment failed"
    rm -f "${PROJECT_NAME}-${ENVIRONMENT}.zip"
    exit 1
fi

# Clean up local files
echo_info "Cleaning up local files..."
rm -f "${PROJECT_NAME}-${ENVIRONMENT}.zip"

# Get stack outputs
echo_info "Deployment completed successfully!"
echo ""
echo_info "Stack Outputs:"
aws cloudformation describe-stacks \
  --stack-name "${STACK_NAME}" \
  --region "${REGION}" \
  --query "Stacks[0].Outputs[?OutputKey=='ApiGatewayRestApiUrl'].OutputValue" \
  --output text

API_URL=$(aws cloudformation describe-stacks \
  --stack-name "${STACK_NAME}" \
  --region "${REGION}" \
  --query "Stacks[0].Outputs[?OutputKey=='ApiGatewayRestApiUrl'].OutputValue" \
  --output text)

if [[ -n "$API_URL" ]]; then
    echo ""
    echo_info "Test your API:"
    echo "  Health check: curl $API_URL/health"
    echo "  Hello endpoint: curl '$API_URL/hello?name=World'"
    echo "  Echo endpoint: curl -X POST $API_URL/echo -H 'Content-Type: application/json' -d '{\"message\": \"test\"}'"
fi