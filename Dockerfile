# ---- product-service ----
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

ENV PORT=3001

# Port this service listens on
EXPOSE 3001

# Start the service
CMD ["node", "index.js"]
