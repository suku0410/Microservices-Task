# Microservices Containerization with Docker & Docker Compose (AWS EC2)

This project containerizes four Node.js (Express) microservices and runs them with Docker Compose on an AWS EC2 instance.

| Service          | Port | Container name    | Endpoints                                   |
|------------------|------|-------------------|---------------------------------------------|
| User Service     | 3000 | `user-service`    | `/health`, `/users`                         |
| Product Service  | 3001 | `product-service` | `/health`, `/products`                      |
| Order Service    | 3002 | `order-service`   | `/health`, `GET /orders`, `POST /orders`    |
| Gateway Service  | 3003 | `gateway-service` | `/health`, `/api/users`, `/api/products`, `/api/orders` (GET, POST) |

All containers join a shared bridge network, `microservices-net`. The gateway reaches the other services by their service names (`http://user-service:3000`, `http://product-service:3001`, `http://order-service:3002`), which Docker's internal DNS resolves on that network.

## Project Structure

```
Microservices/
├── user-service/
│   ├── Dockerfile
│   ├── app.js
│   └── package.json
├── product-service/
│   ├── Dockerfile
│   ├── app.js
│   └── package.json
├── order-service/
│   ├── Dockerfile
│   ├── app.js
│   └── package.json
├── gateway-service/
│   ├── Dockerfile
│   ├── app.js
│   └── package.json
├── docker-compose.yml
└── README.md
```

## Dockerfile Overview

Each service uses the same Dockerfile pattern:

```dockerfile
FROM node:18-alpine            # official, lightweight Node.js LTS image
WORKDIR /usr/src/app           # working directory
COPY package*.json ./          # copy dependency manifest first (layer caching)
RUN npm install --omit=dev     # install dependencies (express, axios)
COPY . .                       # copy application source
EXPOSE 3000                    # 3000 / 3001 / 3002 / 3003 per service
CMD ["node", "app.js"]         # start the service
```

A `.dockerignore` in each service keeps `node_modules` and logs out of the image.

## docker-compose.yml Overview

- Defines the four services, each built from its own folder
- Maps host ports to container ports: `3000:3000`, `3001:3001`, `3002:3002`, `3003:3003`
- Attaches every service to the shared `microservices-net` bridge network
- `depends_on` starts the backend services before the gateway
- `restart: unless-stopped` restarts containers if they crash

---

## Setup on AWS EC2

### 1. Launch an EC2 instance
- **AMI:** Ubuntu Server 24.04 LTS (or 22.04)
- **Instance type:** `t2.micro` / `t3.micro` (free tier eligible)
- **Key pair:** create or select one and download the `.pem` file
- **Storage:** 8–16 GB

### 2. Configure the Security Group (inbound rules)

| Type       | Port range | Source               | Purpose               |
|------------|------------|----------------------|-----------------------|
| SSH        | 22         | My IP                | Connect to the server |
| Custom TCP | 3000–3003  | 0.0.0.0/0 (or My IP) | Access the services   |

### 3. Connect to the instance
```bash
chmod 400 my-key.pem
ssh -i my-key.pem ubuntu@<EC2-PUBLIC-IP>
```

### 4. Install Docker, Docker Compose and Git
```bash
sudo apt update
sudo apt install -y git curl
curl -fsSL https://get.docker.com | sudo sh     # Docker Engine + Compose plugin
sudo usermod -aG docker ubuntu                  # run docker without sudo
newgrp docker                                   # apply group change
docker --version
docker compose version
```

### 5. Clone the forked repository
```bash
git clone https://github.com/<your-username>/Microservices-Task.git
cd Microservices-Task/Microservices
```

### 6. Build and start all services
```bash
docker compose up --build -d
docker compose ps
```
All four containers should show `Up`. To watch the startup logs:
```bash
docker compose logs -f
```

### 7. Stop the services
```bash
docker compose down
```

> On a local machine with Docker Desktop, the same commands work from the `Microservices/` folder (`docker-compose up --build` with Compose v1).

---

## How to Test Each Service

Run these on the EC2 instance (`localhost`), or from your own machine by replacing `localhost` with the EC2 public IP.

### User Service (3000)
```bash
curl http://localhost:3000/health
curl http://localhost:3000/users
```
Expected: `[{"id":1,"name":"John Doe"},{"id":2,"name":"Jane Smith"}]`

### Product Service (3001)
```bash
curl http://localhost:3001/health
curl http://localhost:3001/products
```
Expected: `[{"id":1,"name":"Laptop","price":999},{"id":2,"name":"Phone","price":699}]`

### Order Service (3002)
```bash
curl http://localhost:3002/health
curl http://localhost:3002/orders
curl -X POST http://localhost:3002/orders \
     -H "Content-Type: application/json" \
     -d '{"userId": 1, "productId": 2}'
```

### Gateway Service (3003) – tests communication over the Docker network
```bash
curl http://localhost:3003/health
curl http://localhost:3003/api/users
curl http://localhost:3003/api/products
curl http://localhost:3003/api/orders
curl -X POST http://localhost:3003/api/orders \
     -H "Content-Type: application/json" \
     -d '{"userId": 2, "productId": 1}'
```
If `/api/users` and `/api/products` return data through port 3003, the gateway is reaching the other containers over `microservices-net`.

### From a browser
```
http://<EC2-PUBLIC-IP>:3000/users
http://<EC2-PUBLIC-IP>:3001/products
http://<EC2-PUBLIC-IP>:3002/orders
http://<EC2-PUBLIC-IP>:3003/api/users
```

### Inspect the shared network
```bash
docker network ls
docker network inspect microservices_microservices-net
```

---

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `curl localhost` works on EC2 but the browser times out | Security Group port closed | Add an inbound rule for TCP 3000–3003 |
| `permission denied ... /var/run/docker.sock` | User not in `docker` group | `sudo usermod -aG docker ubuntu`, then `newgrp docker` or reconnect SSH |
| `port is already allocated` | Another process uses 3000–3003 | `sudo lsof -i :3000` and stop it, or `docker compose down` old containers |
| Gateway returns `{"error":"Error fetching users"}` | Backend container down, or service renamed | `docker compose ps` / `docker compose logs user-service`; service names in `docker-compose.yml` must stay `user-service`, `product-service`, `order-service` |
| `no configuration file provided` | Running from the wrong folder | `cd Microservices-Task/Microservices` |
| Build hangs or instance freezes on t2.micro | Only 1 GB RAM | Add swap: `sudo fallocate -l 1G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile` |
| Code changes not reflected | Cached image | `docker compose up --build -d` or `docker compose build --no-cache` |
| `Cannot GET /` in the browser | No route defined at `/` | Use `/health` or the endpoints listed above |
| Public IP changed | Instance was stopped/started | Use the new IP from the EC2 console, or attach an Elastic IP |
| Orders disappear after restart | Orders are stored in memory | Expected behaviour; there is no database |

Useful commands:
```bash
docker compose ps                     # container status
docker compose logs gateway-service   # logs of one service
docker compose restart user-service   # restart one service
docker compose down --rmi all         # remove containers and images
```

---

## Screenshots

### All containers running in Docker (`docker compose ps`)
![docker compose ps](docker_compose_ps.jpg)

### User Service – `http://<EC2-PUBLIC-IP>:3000/users`
![User Service](3000.jpg)

### Product Service – `http://<EC2-PUBLIC-IP>:3001/products`
![Product Service](3001.jpg)

### Order Service – `http://<EC2-PUBLIC-IP>:3002/orders`
![Order Service](3002.jpg)

### Gateway Service – `http://<EC2-PUBLIC-IP>:3003/api/users`
![Gateway Service](3003.jpg)
