# TypeScript Lambda with CloudFormation

A serverless TypeScript API built with AWS Lambda and API Gateway, deployed using CloudFormation Infrastructure as Code.

## 🛠️ Architecture

- **Lambda Function**: TypeScript-based serverless function
- **API Gateway**: REST API with CORS support
- **CloudFormation**: Infrastructure as Code with multi-environment support
- **S3**: Deployment artifacts storage
- **CloudWatch**: Logging and monitoring
- **SQS**: Dead letter queue for error handling

## 📚 API Endpoints

| Method    | Path                 | Description                              |
| --------- | -------------------- | ---------------------------------------- |
| `GET`     | `/`                  | API information and available endpoints  |
| `GET`     | `/health`            | Health check endpoint                    |
| `GET`     | `/hello?name=<name>` | Hello world with optional name parameter |
| `POST`    | `/echo`              | Echo back request data                   |
| `OPTIONS` | `/*`                 | CORS preflight support                   |

## 🚀 Quick Start

### Prerequisites

- Node.js 18.x or later
- AWS CLI configured with appropriate permissions
- AWS account with permissions to create Lambda, API Gateway, IAM, and S3 resources

### Installation

1. **Clone and install dependencies**

   ```bash
   git clone <your-repo>
   cd ts-lambda-cloudformation
   npm install
   ```

2. **Deploy S3 artifacts bucket** (one-time setup)

   ```bash
   npm run deploy:bucket
   ```

3. **Deploy to development environment**

   ```bash
   npm run deploy:dev
   ```

4. **Test the API**
   ```bash
   # The deploy script will output your API URL
   curl https://your-api-id.execute-api.region.amazonaws.com/v1/health
   ```

## 📑 Project Structure

```
├── src/
│   ├── index.ts              # Main Lambda handler
│   └── __tests__/            # Unit tests
├── infrastructure/
│   ├── template.yaml         # Main CloudFormation template
│   └── artifacts-bucket.yaml # S3 bucket for deployment artifacts
├── parameters/
│   ├── dev.json             # Development environment parameters
│   ├── staging.json          # Staging environment parameters
│   └── prod.json             # Production environment parameters
├── scripts/
│   ├── deploy.sh             # Main deployment script
│   ├── deploy-bucket.sh      # S3 bucket deployment script
│   └── package.sh            # Build and package script
├── dist/                     # Compiled JavaScript (generated)
├── package.json
├── tsconfig.json
└── README.md
```

## 🛠️ Development

### Build and Test

```bash
# Install dependencies
npm install

# Build TypeScript
npm run build

# Run tests
npm test

# Run tests with coverage
npm run test:coverage

# Lint code
npm run lint

# Fix linting issues
npm run lint:fix

# Watch mode for development
npm run build:watch
```

### Local Development

```bash
# Start local API Gateway simulation (requires SAM CLI)
npm run local

# Invoke function locally
npm run invoke:local
```

## 🛠️ Deployment

### Environment Configuration

The project supports three environments with different configurations:

| Setting       | Dev         | Staging | Prod    |
| ------------- | ----------- | ------- | ------- |
| Memory        | 256MB       | 512MB   | 1024MB  |
| Timeout       | 30s         | 60s     | 300s    |
| Log Level     | DEBUG       | INFO    | ERROR   |
| X-Ray         | PassThrough | Active  | Active  |
| Log Retention | 7 days      | 14 days | 30 days |

### Deployment Commands

```bash
# One-time setup: Deploy S3 artifacts bucket
npm run deploy:bucket

# Deploy to specific environments
npm run deploy:dev
npm run deploy:staging
npm run deploy:prod

# Build only (without deployment)
npm run build
npm run package

# Deploy with custom settings
scripts/deploy.sh dev --region us-west-2
scripts/deploy.sh prod --skip-build
```

### Manual Deployment

```bash
# Build and package
npm run build

# Deploy manually
aws cloudformation package \
  --template-file infrastructure/template.yaml \
  --s3-bucket your-artifacts-bucket \
  --output-template-file packaged-template.yaml

aws cloudformation deploy \
  --template-file packaged-template.yaml \
  --stack-name ts-lambda-api-dev \
  --parameter-overrides file://parameters/dev.json \
  --capabilities CAPABILITY_NAMED_IAM
```

## 📊 Monitoring

### CloudWatch Logs

```bash
# View Lambda logs
aws logs tail /aws/lambda/ts-lambda-api-function-dev --follow

# View API Gateway logs
aws logs tail API-Gateway-Execution-Logs_your-api-id/dev --follow
```

### Metrics and Alarms

- **Lambda Errors**: Triggers alarm if > 5 errors in 10 minutes (prod only)
- **API Gateway 5xx**: Triggers alarm if > 10 server errors in 10 minutes (prod only)
- **Custom Metrics**: Available in CloudWatch console

## 🛡️ Security

### IAM Permissions

- Lambda execution role with minimal required permissions
- S3 bucket with encrypted storage and restricted access
- API Gateway with CORS configuration
- CloudWatch logs with appropriate retention policies

### Best Practices

- All S3 communications use HTTPS
- Lambda environment variables for configuration
- Dead letter queues for error handling
- X-Ray tracing enabled in staging and production

## 📝 Configuration

### Environment Variables

The Lambda function uses these environment variables:

- `ENVIRONMENT`: Current environment (dev/staging/prod)
- `LOG_LEVEL`: Logging level (DEBUG/INFO/WARN/ERROR)
- `PROJECT_NAME`: Project name for resource identification
- `NODE_ENV`: Node.js environment (development/production)

### Parameter Files

Customize deployment parameters in `parameters/` directory:

```json
{
  "ParameterKey": "Environment",
  "ParameterValue": "dev"
},
{
  "ParameterKey": "AllowedOrigins",
  "ParameterValue": "https://yourapp.com,https://admin.yourapp.com"
}
```

## 🔧 Troubleshooting

### Common Issues

1. **Deployment fails with S3 bucket not found**

   ```bash
   npm run deploy:bucket
   ```

2. **TypeScript compilation errors**

   ```bash
   npm run lint:fix
   npx tsc --noEmit
   ```

3. **Lambda function timeout**

   - Increase timeout in environment mappings in `infrastructure/template.yaml`
   - Check CloudWatch logs for performance bottlenecks

4. **CORS errors**
   - Update `AllowedOrigins` in parameter files
   - Verify CORS headers in response

### Debug Commands

```bash
# Check AWS CLI configuration
aws sts get-caller-identity

# Validate CloudFormation template
aws cloudformation validate-template --template-body file://infrastructure/template.yaml

# Get stack events
aws cloudformation describe-stack-events --stack-name ts-lambda-api-dev

# Get stack outputs
aws cloudformation describe-stacks --stack-name ts-lambda-api-dev --query 'Stacks[0].Outputs'
```

## 📚 Resources

- [AWS Lambda Developer Guide](https://docs.aws.amazon.com/lambda/latest/dg/)
- [API Gateway Developer Guide](https://docs.aws.amazon.com/apigateway/latest/developerguide/)
- [CloudFormation User Guide](https://docs.aws.amazon.com/AWSCloudFormation/latest/UserGuide/)
- [TypeScript Documentation](https://www.typescriptlang.org/docs/)

## 📝 License

MIT License - see LICENSE file for details.
