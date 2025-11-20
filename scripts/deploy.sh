#!/bin/bash

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PROJECT_NAME="ts-lambda-api"
REGION="us-east-1"
TEMPLATE_FILE="infrastructure/template.yaml"
PACKAGED_TEMPLATE="packaged-template.yaml"

# Function to print colored output
print_status() {
    echo -e "${GREEN}✓${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

# Usage function
show_usage() {
    echo "Usage: $0 <environment> [options]"
    echo "Deploy TypeScript Lambda function and API Gateway to AWS"
    echo ""
    echo "Environments:"
    echo "  dev       Development environment"
    echo "  staging   Staging environment"
    echo "  prod      Production environment"
    echo ""
    echo "Options:"
    echo "  --project-name   Project name (default: ts-lambda-api)"
    echo "  --region         AWS region (default: us-east-1)"
    echo "  --skip-build     Skip TypeScript build step"
    echo "  --help           Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 dev"
    echo "  $0 prod --region us-west-2"
    echo "  $0 staging --skip-build"
}

# Parse arguments
ENVIRONMENT=""
SKIP_BUILD=false

while [[ $# -gt 0 ]]; do
    case $1 in
        dev|staging|prod)
            if [[ -z "$ENVIRONMENT" ]]; then
                ENVIRONMENT="$1"
            else
                print_error "Environment already specified: $ENVIRONMENT"
                exit 1
            fi
            shift
            ;;
        --project-name)
            PROJECT_NAME="$2"
            shift 2
            ;;
        --region)
            REGION="$2"
            shift 2
            ;;
        --skip-build)
            SKIP_BUILD=true
            shift
            ;;
        --help)
            show_usage
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
done

# Validate environment
if [[ -z "$ENVIRONMENT" ]]; then
    print_error "Environment is required"
    show_usage
    exit 1
fi

if [[ ! "$ENVIRONMENT" =~ ^(dev|staging|prod)$ ]]; then
    print_error "Invalid environment: $ENVIRONMENT. Must be dev, staging, or prod"
    exit 1
fi

echo "🚀 Deploying $PROJECT_NAME to $ENVIRONMENT environment..."
echo ""

# Configuration
STACK_NAME="${PROJECT_NAME}-${ENVIRONMENT}"
PARAMETER_FILE="parameters/${ENVIRONMENT}.json"

# Check if we're in the right directory
if [[ ! -f "package.json" ]]; then
    print_error "package.json not found. Please run this script from the project root."
    exit 1
fi

# Check required files
if [[ ! -f "$TEMPLATE_FILE" ]]; then
    print_error "Template file not found: $TEMPLATE_FILE"
    exit 1
fi

if [[ ! -f "$PARAMETER_FILE" ]]; then
    print_error "Parameter file not found: $PARAMETER_FILE"
    exit 1
fi

# Load environment variables if .env file exists
if [[ -f ".env" ]]; then
    print_status "Loading environment variables from .env"
    source .env
fi

# Check for artifacts bucket
if [[ -z "$ARTIFACTS_BUCKET" ]]; then
    print_error "ARTIFACTS_BUCKET not set. Run 'npm run deploy:bucket' first."
    exit 1
fi

# Check AWS CLI and credentials
if ! command -v aws &> /dev/null; then
    print_error "AWS CLI is not installed. Please install it first."
    exit 1
fi

if ! aws sts get-caller-identity &> /dev/null; then
    print_error "AWS credentials not configured or invalid."
    print_info "Run 'aws configure' to set up your credentials"
    exit 1
fi

# Get AWS info
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
AWS_REGION=${AWS_REGION:-$REGION}

print_info "Environment: $ENVIRONMENT"
print_info "Project: $PROJECT_NAME"
print_info "Region: $AWS_REGION"
print_info "Account ID: $AWS_ACCOUNT_ID"
print_info "Stack name: $STACK_NAME"
print_info "Artifacts bucket: $ARTIFACTS_BUCKET"

# Build TypeScript if not skipping
if [[ "$SKIP_BUILD" == "false" ]]; then
    print_status "Building TypeScript..."
    npm run build
    
    # Check if build was successful
    if [[ ! -f "dist/index.js" ]]; then
        print_error "Build failed. dist/index.js not found"
        exit 1
    fi
    print_status "Build completed"
else
    print_warning "Skipping build step"
    if [[ ! -f "dist/index.js" ]]; then
        print_error "No built files found. Run 'npm run build' first or remove --skip-build flag"
        exit 1
    fi
fi

# Package the CloudFormation template
print_status "Packaging CloudFormation template..."
aws cloudformation package \
    --template-file "$TEMPLATE_FILE" \
    --s3-bucket "$ARTIFACTS_BUCKET" \
    --s3-prefix "$ENVIRONMENT" \
    --output-template-file "$PACKAGED_TEMPLATE" \
    --region "$AWS_REGION"

if [[ ! -f "$PACKAGED_TEMPLATE" ]]; then
    print_error "Failed to package template"
    exit 1
fi

print_status "Template packaged successfully"

# Check if stack exists
print_info "Checking if stack exists..."
if aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$AWS_REGION" &> /dev/null; then
    print_warning "Stack $STACK_NAME already exists. Updating..."
    ACTION="update"
else
    print_status "Creating new stack $STACK_NAME..."
    ACTION="create"
fi

# Deploy the stack
print_status "Deploying stack..."
aws cloudformation deploy \
    --template-file "$PACKAGED_TEMPLATE" \
    --stack-name "$STACK_NAME" \
    --parameter-overrides file://"$PARAMETER_FILE" \
    --capabilities CAPABILITY_NAMED_IAM \
    --region "$AWS_REGION" \
    --tags \
        Environment="$ENVIRONMENT" \
        Project="$PROJECT_NAME" \
        ManagedBy="CloudFormation" \
        DeployedBy="$USER" \
        DeployedAt="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Clean up packaged template
rm -f "$PACKAGED_TEMPLATE"

# Get stack outputs
print_status "Getting stack outputs..."
API_URL=$(aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --region "$AWS_REGION" \
    --query 'Stacks[0].Outputs[?OutputKey==`ApiGatewayRestApiUrl`].OutputValue' \
    --output text 2>/dev/null || echo "N/A")

LAMBDA_NAME=$(aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --region "$AWS_REGION" \
    --query 'Stacks[0].Outputs[?OutputKey==`LambdaFunctionName`].OutputValue' \
    --output text 2>/dev/null || echo "N/A")

echo ""
print_status "Deployment completed successfully!"
print_status "Stack name: $STACK_NAME"
print_status "API URL: $API_URL"
print_status "Lambda function: $LAMBDA_NAME"

# Test endpoints
if [[ "$API_URL" != "N/A" ]]; then
    echo ""
    print_info "Testing API endpoints..."
    
    echo "📋 Test commands:"
    echo "  Health check:  curl $API_URL/health"
    echo "  Hello endpoint: curl \"$API_URL/hello?name=World\""
    echo "  Echo endpoint:  curl -X POST $API_URL/echo -H \"Content-Type: application/json\" -d '{\"message\": \"test\"}'"
    
    # Quick health check
    if command -v curl &> /dev/null; then
        print_info "Running health check..."
        HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "$API_URL/health" || echo "000")
        if [[ "$HTTP_STATUS" == "200" ]]; then
            print_status "Health check passed! API is responding"
        else
            print_warning "Health check failed (HTTP $HTTP_STATUS). API might still be starting up."
        fi
    fi
fi

echo ""
print_warning "Next steps:"
case $ENVIRONMENT in
    dev)
        echo "1. Test your API endpoints"
        echo "2. Make changes to src/index.ts"
        echo "3. Redeploy: npm run deploy:dev"
        ;;
    staging)
        echo "1. Run integration tests"
        echo "2. Verify with stakeholders"
        echo "3. Deploy to production: npm run deploy:prod"
        ;;
    prod)
        echo "1. Monitor CloudWatch logs and metrics"
        echo "2. Set up monitoring alerts"
        echo "3. Document API endpoints"
        ;;
esac

echo ""