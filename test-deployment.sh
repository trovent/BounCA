#!/bin/bash
# Complete BounCA deployment test in container

set -e

PACKAGE_VERSION="0.5.0-1"
PACKAGE_NAME="bounca_${PACKAGE_VERSION}_amd64.deb"
PACKAGE_PATH="../${PACKAGE_NAME}"
IMAGE_NAME="bounca-test"
CONTAINER_NAME="bounca-test-instance"

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Detect container runtime (Docker or Podman)
if command -v docker &> /dev/null; then
    CONTAINER_CMD="docker"
elif command -v podman &> /dev/null; then
    CONTAINER_CMD="podman"
else
    echo -e "${RED}Error: Neither docker nor podman found. Please install Docker or Podman.${NC}"
    exit 1
fi

echo -e "${GREEN}=== BounCA Full Deployment Test ===${NC}"
echo -e "${YELLOW}Using container runtime: ${CONTAINER_CMD}${NC}"
echo ""

# Check if package exists
if [ ! -f "$PACKAGE_PATH" ]; then
    echo -e "${RED}Error: Package not found at $PACKAGE_PATH${NC}"
    echo "Build it first with: dpkg-buildpackage -us -uc -b"
    exit 1
fi

# Stop and remove existing container
echo -e "${YELLOW}Cleaning up existing test container...${NC}"
$CONTAINER_CMD stop "$CONTAINER_NAME" 2>/dev/null || true
$CONTAINER_CMD rm "$CONTAINER_NAME" 2>/dev/null || true
$CONTAINER_CMD rmi "$IMAGE_NAME" 2>/dev/null || true

# Build container image
echo -e "${YELLOW}Building test container image...${NC}"
cp "$PACKAGE_PATH" .
$CONTAINER_CMD build -f Containerfile.test -t "$IMAGE_NAME" .
rm -f "$PACKAGE_NAME"

# Run container with systemd
echo -e "${YELLOW}Starting container with systemd...${NC}"
$CONTAINER_CMD run -d \
    --name "$CONTAINER_NAME" \
    --privileged \
    -p 8080:80 \
    -p 8443:443 \
    --tmpfs /tmp \
    --tmpfs /run \
    --tmpfs /run/lock \
    -v /sys/fs/cgroup:/sys/fs/cgroup:ro \
    "$IMAGE_NAME"

# Wait for systemd to be ready
echo -e "${YELLOW}Waiting for systemd to initialize...${NC}"
sleep 5

# Start PostgreSQL
echo -e "${YELLOW}Starting PostgreSQL...${NC}"
$CONTAINER_CMD exec "$CONTAINER_NAME" systemctl start postgresql
sleep 2

# Run database migrations
echo -e "${YELLOW}Running database migrations...${NC}"
$CONTAINER_CMD exec "$CONTAINER_NAME" su -s /bin/sh bounca -c \
    "/opt/bounca/bin/manage.py migrate"

# Create superuser (non-interactive)
echo -e "${YELLOW}Creating admin user (admin/admin)...${NC}"
$CONTAINER_CMD exec "$CONTAINER_NAME" su -s /bin/sh bounca -c \
    "DJANGO_SUPERUSER_PASSWORD=admin \
     /opt/bounca/bin/manage.py createsuperuser \
     --noinput --username admin --email admin@example.com" || true

# Start BounCA service
echo -e "${YELLOW}Starting BounCA service...${NC}"
$CONTAINER_CMD exec "$CONTAINER_NAME" systemctl start bounca
sleep 2

# Start Nginx
echo -e "${YELLOW}Starting Nginx...${NC}"
$CONTAINER_CMD exec "$CONTAINER_NAME" systemctl start nginx

# Check services status
echo ""
echo -e "${GREEN}=== Services Status ===${NC}"
$CONTAINER_CMD exec "$CONTAINER_NAME" systemctl status postgresql --no-pager -l || true
echo ""
$CONTAINER_CMD exec "$CONTAINER_NAME" systemctl status bounca --no-pager -l || true
echo ""
$CONTAINER_CMD exec "$CONTAINER_NAME" systemctl status nginx --no-pager -l || true

# Get container IP
CONTAINER_IP=$($CONTAINER_CMD inspect -f '{{.NetworkSettings.IPAddress}}' "$CONTAINER_NAME" 2>/dev/null || echo "127.0.0.1")
HOST_IP=$(ip route get 1.1.1.1 | grep -oP 'src \K\S+' 2>/dev/null || echo "127.0.0.1")

echo ""
echo -e "${GREEN}=== Deployment Complete ===${NC}"
echo ""
echo "Access BounCA at:"
echo "  - http://localhost:8080 (from this machine)"
echo "  - http://${HOST_IP}:8080 (from LAN)"
echo "  - http://${CONTAINER_IP} (direct container access)"
echo ""
echo "Admin credentials:"
echo "  Username: admin"
echo "  Password: admin"
echo ""
echo -e "${YELLOW}Firewall note:${NC}"
echo "If LAN access doesn't work, check your firewall:"
echo "  sudo ufw allow 8080/tcp    # Ubuntu/Debian with ufw"
echo "  sudo firewall-cmd --add-port=8080/tcp --permanent  # RHEL/Fedora"
echo ""
echo -e "${YELLOW}Quick test commands:${NC}"
echo "  curl http://localhost:8080                            # Test HTTP access"
echo "  $CONTAINER_CMD exec -it $CONTAINER_NAME bash         # Interactive shell"
echo "  $CONTAINER_CMD exec $CONTAINER_NAME systemctl restart bounca  # Restart service"
echo "  $CONTAINER_CMD logs $CONTAINER_NAME                   # View container logs"
echo ""
echo -e "${YELLOW}Service logs:${NC}"
echo "  $CONTAINER_CMD exec $CONTAINER_NAME journalctl -u bounca -f  # Follow BounCA logs"
echo "  $CONTAINER_CMD exec $CONTAINER_NAME tail -f /var/log/nginx/bounca-access.log"
echo "  $CONTAINER_CMD exec $CONTAINER_NAME tail -f /var/log/nginx/bounca-error.log"
echo ""
echo -e "${YELLOW}Cleanup:${NC}"
echo "  $CONTAINER_CMD stop $CONTAINER_NAME && $CONTAINER_CMD rm $CONTAINER_NAME"
echo ""

# Test HTTP access
echo -e "${YELLOW}Testing HTTP access...${NC}"
sleep 2
if curl -s -o /dev/null -w "%{http_code}" http://localhost:8080 | grep -q "^[23]"; then
    echo -e "${GREEN}✓ HTTP server is responding${NC}"
else
    echo -e "${RED}✗ HTTP server is not responding${NC}"
    echo "Check logs with: $CONTAINER_CMD exec $CONTAINER_NAME journalctl -u bounca -n 50"
fi

echo ""
