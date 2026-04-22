# docker/ingress/Dockerfile
# Multi-stage Docker build for Layer 1 Ingress API

# ── Stage 1: deps ─────────────────────────────────────────────────────────────
FROM node:20-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --only=production

# ── Stage 2: build ────────────────────────────────────────────────────────────
FROM node:20-alpine AS build
WORKDIR /app
COPY package.json package-lock.json tsconfig.json ./
RUN npm ci
COPY src ./src
RUN npm run build

# ── Stage 3: production ───────────────────────────────────────────────────────
FROM node:20-alpine AS production
LABEL org.opencontainers.image.source="https://github.com/appzgen/auto-mate"
LABEL org.opencontainers.image.description="AUTO-MATE Layer 1 Ingress API"

# Security: run as non-root
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
WORKDIR /app

# Copy production node_modules from deps stage
COPY --from=deps /app/node_modules ./node_modules

# Copy compiled JS from build stage
COPY --from=build /app/dist ./dist

# Copy package.json for npm start
COPY package.json ./

USER appuser

ENV NODE_ENV=production
ENV PORT=3000
ENV METRICS_PORT=9090

EXPOSE 3000 9090

HEALTHCHECK --interval=10s --timeout=5s --start-period=15s --retries=5 \
  CMD wget -qO- http://localhost:3000/health || exit 1

CMD ["node", "dist/index.js"]
