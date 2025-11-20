#!/bin/bash

set -e

echo "🏗️  Building TypeScript Lambda function..."

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Project configuration
PROJECT_NAME="ts-lambda-api"
BUILD_DIR="dist"
SOURCE_DIR="src"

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

# Check if we're in the right directory
if [[ ! -f "package.json" ]]; then
    print_error "package.json not found. Please run this script from the project root."
    exit 1
fi

# Clean previous build
print_status "Cleaning previous build..."
rm -rf "$BUILD_DIR"

# Install dependencies if node_modules doesn't exist
if [[ ! -d "node_modules" ]]; then
    print_status "Installing dependencies..."
    npm ci
else
    print_status "Dependencies already installed"
fi

# Run TypeScript compilation
print_status "Compiling TypeScript..."
npx tsc

# Check if compilation was successful
if [[ ! -f "$BUILD_DIR/index.js" ]]; then
    print_error "TypeScript compilation failed. index.js not found in $BUILD_DIR"
    exit 1
fi

# Copy package.json to dist for dependencies
print_status "Copying package.json..."
cp package.json "$BUILD_DIR/"

# Install only production dependencies in dist
print_status "Installing production dependencies..."
cd "$BUILD_DIR"
npm ci --only=production --silent

# Remove unnecessary files
print_status "Cleaning up unnecessary files..."
rm -f package.json package-lock.json
rm -rf .npm

# Go back to project root
cd ..

# Get build size
BUILD_SIZE=$(du -sh "$BUILD_DIR" | cut -f1)
print_status "Build completed successfully!"
print_status "Build directory: $BUILD_DIR"
print_status "Build size: $BUILD_SIZE"

# List contents
echo ""
echo "📦 Build contents:"
find "$BUILD_DIR" -type f | head -20
if [[ $(find "$BUILD_DIR" -type f | wc -l) -gt 20 ]]; then
    echo "... and $(( $(find "$BUILD_DIR" -type f | wc -l) - 20 )) more files"
fi

echo ""
print_status "Package is ready for deployment!"
print_warning "Next step: Run 'npm run deploy:<environment>' to deploy"

echo ""