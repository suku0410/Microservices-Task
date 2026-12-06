# ---- gateway-service ----
# Lightweight official Node.js LTS image
FROM node:18-alpine

# Working directory inside the container
WORKDIR /usr/src/app

# Copy dependency manifests first to take advantage of Docker layer caching
COPY package*.json ./

# Install production dependencies only
RUN npm install --omit=dev

# Copy the rest of the source code
COPY . .

ENV PORT=3003

# Port this service listens on
EXPOSE 3003

# Start the service
CMD ["node", "index.js"]
