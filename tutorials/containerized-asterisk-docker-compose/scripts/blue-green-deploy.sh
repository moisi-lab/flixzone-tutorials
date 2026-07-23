# 1. Build the new image
docker build -t asterisk:21-v2 ./asterisk/

# 2. Start new container alongside the old one
docker compose up -d --no-deps --scale asterisk=2 asterisk

# 3. Verify the new container is healthy
docker compose ps

# 4. Drain calls from the old container
# (stop sending new calls to it via Kamailio dispatcher)
# Wait for active calls to finish naturally

# 5. Remove the old container
docker compose up -d --no-deps --scale asterisk=1 asterisk

# 6. Or use rolling updates (Docker Compose does not natively
#    support this, but Docker Swarm/Kubernetes do)
