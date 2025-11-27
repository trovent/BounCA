#!/usr/bin/env bash

# BounCA Development Environment Setup Script
# This script performs one-time initialization for the development environment.
# After running this, use the documented multi-terminal workflow in DEVELOPMENT.md

set -e  # Exit on error

WORKDIR="$(cd "$(dirname "$0")" && pwd)"
cd "$WORKDIR"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}BounCA Development Environment Setup${NC}"
echo -e "${BLUE}========================================${NC}\n"

# Check prerequisites
echo -e "${BLUE}[1/9] Checking prerequisites...${NC}"

# Check Python version
if ! command -v python3 &> /dev/null; then
    echo -e "${RED}Error: python3 not found. Please install Python 3.11 or higher.${NC}"
    exit 1
fi

PYTHON_VERSION=$(python3 --version | cut -d' ' -f2 | cut -d'.' -f1,2)
REQUIRED_PYTHON="3.11"
if ! awk -v ver="$PYTHON_VERSION" -v req="$REQUIRED_PYTHON" 'BEGIN{if (ver < req) exit 1}'; then
    echo -e "${YELLOW}Warning: Python $PYTHON_VERSION found, but 3.11+ is recommended.${NC}"
fi

# Check Node.js version
if ! command -v node &> /dev/null; then
    echo -e "${RED}Error: Node.js not found. Please install Node.js 20 or higher.${NC}"
    exit 1
fi

NODE_VERSION=$(node --version | cut -d'v' -f2 | cut -d'.' -f1)
if [ "$NODE_VERSION" -lt 20 ]; then
    echo -e "${YELLOW}Warning: Node.js $NODE_VERSION found, but v20+ is recommended.${NC}"
fi

# Check for Docker or Podman
CONTAINER_CMD=""
if command -v docker &> /dev/null; then
    CONTAINER_CMD="docker"
    COMPOSE_CMD="docker compose"
elif command -v podman &> /dev/null; then
    CONTAINER_CMD="podman"
    if command -v podman-compose &> /dev/null; then
        COMPOSE_CMD="podman-compose"
    else
        echo -e "${RED}Error: podman found but podman-compose not installed.${NC}"
        exit 1
    fi
else
    echo -e "${RED}Error: Neither docker nor podman found. Please install Docker or Podman.${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Python $(python3 --version | cut -d' ' -f2)${NC}"
echo -e "${GREEN}✓ Node.js $(node --version)${NC}"
echo -e "${GREEN}✓ Container runtime: $CONTAINER_CMD${NC}\n"

# Start containers
echo -e "${BLUE}[2/9] Starting PostgreSQL and nginx containers...${NC}"
# Check if containers exist (any state: running, stopped, etc.)
POSTGRES_EXISTS=$($CONTAINER_CMD ps -a --filter "name=.*postgres" --format "{{.ID}}" | wc -l)
NGINX_EXISTS=$($CONTAINER_CMD ps -a --filter "name=.*nginx" --format "{{.ID}}" | wc -l)

if [ "$POSTGRES_EXISTS" -gt 0 ] || [ "$NGINX_EXISTS" -gt 0 ]; then
    # Containers exist - remove and recreate to avoid name conflicts
    echo -e "${YELLOW}Existing containers found, recreating...${NC}"
    $COMPOSE_CMD -f docker-compose.dev.yml down 2>/dev/null || true
fi

# Start containers (creates if needed, starts if stopped)
$COMPOSE_CMD -f docker-compose.dev.yml up -d
echo -e "${GREEN}✓ Containers started${NC}\n"

# Setup services.yaml
echo -e "${BLUE}[3/9] Setting up configuration...${NC}"
if [ ! -f "etc/bounca/services.yaml" ]; then
    cp etc/bounca/services.yaml.example etc/bounca/services.yaml
    echo -e "${GREEN}✓ Created etc/bounca/services.yaml from template${NC}"
    echo -e "${YELLOW}  Note: Default config uses localhost for PostgreSQL.${NC}"
    echo -e "${YELLOW}  Edit etc/bounca/services.yaml to customize (e.g., add LAN IP to django.hosts).${NC}\n"
else
    echo -e "${GREEN}✓ etc/bounca/services.yaml already exists${NC}\n"
fi

# Create Python virtual environment
echo -e "${BLUE}[4/9] Creating Python virtual environment...${NC}"
if [ ! -d "env" ]; then
    python3 -m venv env
    echo -e "${GREEN}✓ Virtual environment created${NC}\n"
else
    echo -e "${GREEN}✓ Virtual environment already exists${NC}\n"
fi

# Activate virtual environment
source env/bin/activate

# Install Python dependencies
echo -e "${BLUE}[5/9] Installing Python dependencies...${NC}"
pip install --upgrade pip > /dev/null
pip install -r requirements.txt
echo -e "${GREEN}✓ Python dependencies installed${NC}\n"

# Wait for PostgreSQL to be ready
echo -e "${BLUE}[6/9] Waiting for PostgreSQL to be ready...${NC}"
# Get container name prefix from compose project
PROJECT_NAME=$(basename "$WORKDIR")
for i in {1..30}; do
    # Find postgres container by name pattern (works for both docker and podman)
    DB_CONTAINER=$($CONTAINER_CMD ps --filter "name=${PROJECT_NAME}.*postgres" --format "{{.ID}}" | head -n 1)
    if [ -n "$DB_CONTAINER" ] && $CONTAINER_CMD exec $DB_CONTAINER pg_isready -U bounca &> /dev/null; then
        echo -e "${GREEN}✓ PostgreSQL is ready${NC}\n"
        break
    fi
    if [ $i -eq 30 ]; then
        echo -e "${RED}Error: PostgreSQL did not start in time${NC}"
        exit 1
    fi
    sleep 1
done

# Run migrations
echo -e "${BLUE}[7/9] Running database migrations...${NC}"
python manage.py migrate
echo -e "${GREEN}✓ Migrations completed${NC}\n"

# Create superuser
echo -e "${BLUE}[8/9] Creating superuser...${NC}"
# Check if a superuser already exists
SUPERUSER_EXISTS=$(python manage.py shell -c "from django.contrib.auth import get_user_model; User = get_user_model(); print('yes' if User.objects.filter(is_superuser=True).exists() else 'no')")
if [ "$SUPERUSER_EXISTS" = "yes" ]; then
    echo -e "${YELLOW}A superuser already exists.${NC}"
    echo -e "What would you like to do?"
    echo -e "  1) Skip (keep existing superuser)"
    echo -e "  2) Add another superuser"
    echo -e "  3) Replace existing superuser(s)"
    read -p "Enter your choice (1-3): " choice
    case $choice in
        1)
            echo -e "${GREEN}✓ Keeping existing superuser${NC}\n"
            ;;
        2)
            echo -e "${YELLOW}Creating additional superuser...${NC}"
            if python manage.py createsuperuser; then
                echo -e "${GREEN}✓ Additional superuser created${NC}\n"
            else
                echo -e "${YELLOW}⚠ Superuser creation cancelled${NC}\n"
            fi
            ;;
        3)
            echo -e "${YELLOW}Deleting existing superuser(s)...${NC}"
            python manage.py shell -c "from django.contrib.auth import get_user_model; User = get_user_model(); deleted = User.objects.filter(is_superuser=True).delete(); print(f'Deleted {deleted[0]} superuser(s)')"
            echo -e "${YELLOW}Creating new superuser...${NC}"
            if python manage.py createsuperuser; then
                echo -e "${GREEN}✓ New superuser created${NC}\n"
            else
                echo -e "${RED}Error: Failed to create superuser${NC}"
                exit 1
            fi
            ;;
        *)
            echo -e "${YELLOW}Invalid choice, skipping superuser creation${NC}\n"
            ;;
    esac
else
    echo -e "${YELLOW}You'll be prompted to create an admin user (Ctrl+C to skip).${NC}"
    if python manage.py createsuperuser; then
        echo -e "${GREEN}✓ Superuser created${NC}\n"
    else
        echo -e "${YELLOW}⚠ Superuser creation skipped${NC}\n"
    fi
fi

# Install frontend dependencies
echo -e "${BLUE}[9/9] Installing frontend dependencies...${NC}"
cd front
npm install
cd ..
echo -e "${GREEN}✓ Frontend dependencies installed${NC}\n"

# Success message and next steps
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Setup completed successfully!${NC}"
echo -e "${GREEN}========================================${NC}\n"

echo -e "${BLUE}Next steps:${NC}"
echo -e "1. Open Terminal 1 and run:"
echo -e "   ${YELLOW}source env/bin/activate${NC}"
echo -e "   ${YELLOW}make runserver${NC}"
echo -e ""
echo -e "2. Open Terminal 2 and run:"
echo -e "   ${YELLOW}cd front${NC}"
echo -e "   ${YELLOW}npm run serve -- --host 0.0.0.0 --port 8081${NC}"
echo -e ""
echo -e "3. Access the application:"
echo -e "   ${YELLOW}http://localhost:8080${NC}"
echo -e ""
echo -e "For LAN access, edit ${YELLOW}etc/bounca/services.yaml${NC} and add your IP to django.hosts"
echo -e ""
echo -e "See ${YELLOW}DEVELOPMENT.md${NC} for more details.\n"
