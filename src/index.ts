import {
  APIGatewayProxyEvent,
  APIGatewayProxyResult,
  Context,
} from "aws-lambda";

// Environment variables
const ENVIRONMENT = process.env.ENVIRONMENT || "dev";
const LOG_LEVEL = process.env.LOG_LEVEL || "INFO";
const PROJECT_NAME = process.env.PROJECT_NAME || "ts-lambda-api";

// Logger utility
const logger = {
  debug: (message: string, data?: unknown) => {
    if (LOG_LEVEL === "DEBUG") {
      console.log(`[DEBUG] ${message}`, data ? JSON.stringify(data) : "");
    }
  },
  info: (message: string, data?: unknown) => {
    if (["DEBUG", "INFO"].includes(LOG_LEVEL)) {
      console.log(`[INFO] ${message}`, data ? JSON.stringify(data) : "");
    }
  },
  warn: (message: string, data?: unknown) => {
    if (["DEBUG", "INFO", "WARN"].includes(LOG_LEVEL)) {
      console.warn(`[WARN] ${message}`, data ? JSON.stringify(data) : "");
    }
  },
  error: (message: string, error?: unknown) => {
    console.error(`[ERROR] ${message}`, error);
  },
};

// CORS headers
const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "Content-Type,X-Amz-Date,Authorization,X-Api-Key,X-Amz-Security-Token",
  "Access-Control-Allow-Methods": "GET,POST,PUT,DELETE,OPTIONS",
  "Content-Type": "application/json",
};

// Response helper
const createResponse = (
  statusCode: number,
  body: unknown,
  additionalHeaders: Record<string, string> = {}
): APIGatewayProxyResult => {
  return {
    statusCode,
    headers: {
      ...corsHeaders,
      ...additionalHeaders,
    },
    body: JSON.stringify(body),
  };
};

// Error response helper
const createErrorResponse = (
  statusCode: number,
  message: string,
  requestId?: string
): APIGatewayProxyResult => {
  return createResponse(statusCode, {
    error: message,
    timestamp: new Date().toISOString(),
    requestId,
    environment: ENVIRONMENT,
  });
};

// Route handlers
const handleGetHealth = async (): Promise<APIGatewayProxyResult> => {
  logger.info("Health check requested");

  return createResponse(200, {
    status: "healthy",
    environment: ENVIRONMENT,
    project: PROJECT_NAME,
    timestamp: new Date().toISOString(),
    version: "1.0.0",
  });
};

const handleGetHello = async (
  event: APIGatewayProxyEvent
): Promise<APIGatewayProxyResult> => {
  const name = event.queryStringParameters?.name || "World";

  logger.info("Hello endpoint called", { name });

  return createResponse(200, {
    message: `Hello, ${name}!`,
    environment: ENVIRONMENT,
    timestamp: new Date().toISOString(),
  });
};

const handlePostEcho = async (
  event: APIGatewayProxyEvent
): Promise<APIGatewayProxyResult> => {
  try {
    const requestBody = event.body ? JSON.parse(event.body) : {};

    logger.info("Echo endpoint called", { bodySize: event.body?.length || 0 });

    return createResponse(200, {
      echo: requestBody,
      headers: event.headers,
      queryStringParameters: event.queryStringParameters,
      pathParameters: event.pathParameters,
      environment: ENVIRONMENT,
      timestamp: new Date().toISOString(),
    });
  } catch (error) {
    logger.error("Error parsing request body", error);
    return createErrorResponse(400, "Invalid JSON in request body");
  }
};

// Main Lambda handler
export const handler = async (
  event: APIGatewayProxyEvent,
  context: Context
): Promise<APIGatewayProxyResult> => {
  const requestId = context.awsRequestId;
  const method = event.httpMethod;
  const path = event.path;

  logger.info("Lambda invoked", {
    method,
    path,
    requestId,
    userAgent: event.headers["User-Agent"],
  });

  try {
    // Handle OPTIONS for CORS preflight
    if (method === "OPTIONS") {
      logger.debug("CORS preflight request");
      return createResponse(200, { message: "CORS preflight successful" });
    }

    // Route handling
    if (method === "GET" && path === "/health") {
      return await handleGetHealth();
    }

    if (method === "GET" && path === "/hello") {
      return await handleGetHello(event);
    }

    if (method === "POST" && path === "/echo") {
      return await handlePostEcho(event);
    }

    // Default route - API information
    if (method === "GET" && path === "/") {
      return createResponse(200, {
        project: PROJECT_NAME,
        environment: ENVIRONMENT,
        version: "1.0.0",
        endpoints: [
          "GET /",
          "GET /health",
          "GET /hello?name=<name>",
          "POST /echo",
        ],
        timestamp: new Date().toISOString(),
      });
    }

    // Route not found
    logger.warn("Route not found", { method, path });
    return createErrorResponse(
      404,
      `Route not found: ${method} ${path}`,
      requestId
    );
  } catch (error) {
    logger.error("Unhandled error in Lambda", error);
    return createErrorResponse(500, "Internal server error", requestId);
  }
};
