import { APIGatewayProxyEvent, Context } from 'aws-lambda';

// Mock environment variables before importing the handler
const mockEnv = {
  ENVIRONMENT: 'test',
  LOG_LEVEL: 'INFO',
  PROJECT_NAME: 'ts-lambda-api'
};

// Set environment variables
Object.assign(process.env, mockEnv);

// Now import the handler after setting environment variables
import { handler } from '../index';

// Mock event helper
const createMockEvent = (
  httpMethod: string,
  path: string,
  body?: string,
  queryStringParameters?: Record<string, string> | null,
  headers?: Record<string, string>
): APIGatewayProxyEvent => ({
  httpMethod,
  path,
  body: body || null,
  queryStringParameters: queryStringParameters || null,
  pathParameters: null,
  headers: headers || {
    "User-Agent": "test-agent",
    "Content-Type": "application/json",
  },
  multiValueHeaders: {},
  multiValueQueryStringParameters: null,
  stageVariables: null,
  requestContext: {
    requestId: "test-request-id",
    stage: "test",
    resourceId: "test-resource",
    httpMethod,
    resourcePath: path,
    path: "/test" + path,
    accountId: "123456789012",
    apiId: "test-api-id",
    protocol: "HTTP/1.1",
    requestTime: "09/Apr/2015:12:34:56 +0000",
    requestTimeEpoch: 1428582896000,
    identity: {
      accessKey: null,
      accountId: null,
      apiKey: null,
      apiKeyId: null,
      caller: null,
      cognitoAuthenticationProvider: null,
      cognitoAuthenticationType: null,
      cognitoIdentityId: null,
      cognitoIdentityPoolId: null,
      principalOrgId: null,
      sourceIp: "127.0.0.1",
      user: null,
      userAgent: "test-agent",
      userArn: null,
      clientCert: null,
    },
    authorizer: null,
  },
  resource: path,
  isBase64Encoded: false,
});

// Mock context
const createMockContext = (): Context => ({
  callbackWaitsForEmptyEventLoop: false,
  functionName: "test-function",
  functionVersion: "1.0.0",
  invokedFunctionArn:
    "arn:aws:lambda:us-east-1:123456789012:function:test-function",
  memoryLimitInMB: "256",
  awsRequestId: "test-request-id",
  logGroupName: "/aws/lambda/test-function",
  logStreamName: "2024/01/01/[$LATEST]abcdef123456",
  getRemainingTimeInMillis: () => 30000,
  done: () => {},
  fail: () => {},
  succeed: () => {},
});

describe('Lambda Handler', () => {
  const mockContext = createMockContext();

  beforeAll(() => {
    // Set environment variables for all tests
    process.env.ENVIRONMENT = 'test';
    process.env.LOG_LEVEL = 'INFO';
    process.env.PROJECT_NAME = 'ts-lambda-api';
  });

  beforeEach(() => {
    // Ensure environment variables are still set
    process.env.ENVIRONMENT = 'test';
    process.env.LOG_LEVEL = 'INFO';
    process.env.PROJECT_NAME = 'ts-lambda-api';
  });

  describe("CORS and OPTIONS", () => {
    it("should handle OPTIONS request for CORS preflight", async () => {
      const event = createMockEvent("OPTIONS", "/test");
      const result = await handler(event, mockContext);

      expect(result.statusCode).toBe(200);
      expect(result.headers).toMatchObject({
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers":
          "Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token",
        "Access-Control-Allow-Methods": "GET,POST,PUT,DELETE,OPTIONS",
        "Content-Type": "application/json",
      });
    });
  });

  describe("Health endpoint", () => {
    it("should return health status", async () => {
      const event = createMockEvent("GET", "/health");
      const result = await handler(event, mockContext);

      expect(result.statusCode).toBe(200);

      const body = JSON.parse(result.body);
      expect(body).toMatchObject({
        status: "healthy",
        environment: "test",
        project: "ts-lambda-api",
        version: "1.0.0",
      });
      expect(body.timestamp).toBeDefined();
    });
  });

  describe("Hello endpoint", () => {
    it("should return hello message with default name", async () => {
      const event = createMockEvent("GET", "/hello");
      const result = await handler(event, mockContext);

      expect(result.statusCode).toBe(200);

      const body = JSON.parse(result.body);
      expect(body.message).toBe("Hello, World!");
      expect(body.environment).toBe("test");
    });

    it("should return hello message with custom name", async () => {
      const event = createMockEvent("GET", "/hello", undefined, {
        name: "Alice",
      });
      const result = await handler(event, mockContext);

      expect(result.statusCode).toBe(200);

      const body = JSON.parse(result.body);
      expect(body.message).toBe("Hello, Alice!");
    });
  });

  describe("Echo endpoint", () => {
    it("should echo request data", async () => {
      const requestBody = { test: "data", number: 42 };
      const event = createMockEvent(
        "POST",
        "/echo",
        JSON.stringify(requestBody)
      );
      const result = await handler(event, mockContext);

      expect(result.statusCode).toBe(200);

      const body = JSON.parse(result.body);
      expect(body.echo).toEqual(requestBody);
      expect(body.environment).toBe("test");
    });

    it("should handle invalid JSON", async () => {
      const event = createMockEvent("POST", "/echo", "invalid-json");
      const result = await handler(event, mockContext);

      expect(result.statusCode).toBe(400);

      const body = JSON.parse(result.body);
      expect(body.error).toBe("Invalid JSON in request body");
    });
  });

  describe("Root endpoint", () => {
    it("should return API information", async () => {
      const event = createMockEvent("GET", "/");
      const result = await handler(event, mockContext);

      expect(result.statusCode).toBe(200);

      const body = JSON.parse(result.body);
      expect(body).toMatchObject({
        project: "ts-lambda-api",
        environment: "test",
        version: "1.0.0",
      });
      expect(body.endpoints).toBeDefined();
      expect(Array.isArray(body.endpoints)).toBe(true);
    });
  });

  describe("404 handling", () => {
    it("should return 404 for unknown routes", async () => {
      const event = createMockEvent("GET", "/unknown");
      const result = await handler(event, mockContext);

      expect(result.statusCode).toBe(404);

      const body = JSON.parse(result.body);
      expect(body.error).toBe("Route not found: GET /unknown");
      expect(body.requestId).toBe("test-request-id");
    });
  });
});
