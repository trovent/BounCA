# BounCA Development Guide

Quick guide for setting up BounCA development environment with hot reload capabilities.

## Prerequisites

- Python 3.11+
- Node.js 20+ and npm
- Docker and Docker Compose (or Podman and podman-compose)
- Git

## Architecture

BounCA uses nginx as a reverse proxy in both production and development:
- **nginx** (port 8080) - Routes all requests
  - `/` → Vue dev server (port 8081) with HMR
  - `/api`, `/admin` → Django dev server (port 8000)
  - `/static` → Django dev server

This architecture ensures consistency between dev and production environments.

## Quick Start

### Option 1: Automated Setup (Recommended)

Run the setup script for one-time initialization:

```bash
./setup-dev.sh
```

This will install all dependencies, configure the database, and create a superuser.

**For LAN access**: After setup, edit `etc/bounca/services.yaml` and add your machine's IP address or hostname to `django.hosts`:
```yaml
django:
  hosts:
    - localhost
    - 192.168.1.100      # Your IP address
    - dev-vm.local       # Or your hostname
```

Then start the dev servers in two terminals:

```bash
# Terminal 1: Backend with hot reload
source env/bin/activate
make runserver

# Terminal 2: Frontend with hot reload
cd front
npm run serve -- --host 0.0.0.0 --port 8081
```

Access at: **http://localhost:8080** or **http://192.168.1.100:8080** (from LAN)

### Option 2: Manual Setup

```bash
# 1. Start PostgreSQL and nginx (Docker or Podman)
docker compose -f docker-compose.dev.yml up -d
# or with Podman: podman-compose -f docker-compose.dev.yml up -d

# 2. Setup backend
cp etc/bounca/services.yaml.example etc/bounca/services.yaml
# Edit etc/bounca/services.yaml:
#   - Change psql.host from 'postgres' to 'localhost'
#   - Set django.debug to True
#   - Add your machine's IP or hostname to django.hosts (for LAN access)
python3 -m venv env
source env/bin/activate
pip install -r requirements.txt
python manage.py migrate
python manage.py createsuperuser

# 3. Run backend with hot reload (Terminal 1)
make runserver  # Port 8000

# 4. Run frontend with hot reload (Terminal 2)
cd front
npm install
npm run serve -- --host 0.0.0.0 --port 8081

# 5. Access application
# Local: http://localhost:8080
# LAN: http://<your-ip-or-hostname>:8080 (e.g., http://192.168.1.100:8080)
```

### Alternative: Local PostgreSQL (No Docker)

```bash
# Install and setup PostgreSQL locally
sudo su - postgres
createuser bounca
createdb --owner=bounca bounca --encoding=UTF8 --template=template0
psql -c "ALTER USER bounca WITH createdb" postgres
exit

# Install nginx locally
sudo apt install nginx

# Copy dev nginx config
sudo cp etc/nginx/dev.conf /etc/nginx/sites-available/bounca-dev
sudo ln -s /etc/nginx/sites-available/bounca-dev /etc/nginx/sites-enabled/
# Edit config to replace dev-host with localhost
sudo systemctl restart nginx

# Continue with backend/frontend setup
```

## Hot Reload

### Backend (Django Development Server)
- **Command**: `make runserver` or `python manage.py runserver 0.0.0.0:8000`
- **Features**: Auto-reloads on `.py` file changes
- **Direct access**: http://localhost:8000 (for API testing only)

### Frontend (Vue CLI with HMR)
- **Command**: `cd front && npm run serve -- --host 0.0.0.0 --port 8081`
- **Features**: Hot Module Replacement, instant updates on `.vue`, `.js` changes
- **Direct access**: http://localhost:8081 (for component testing only)
- **LAN access**: Configured via `vue.config.js` (disableHostCheck: true)

### Nginx Proxy (Recommended Access Point)
- **Access**: http://localhost:8080
- **Routes**: All requests properly (frontend SPA + backend API)
- **Why needed**: Vue app uses relative URLs for API calls, requires single origin

## Configuration

### services.yaml
Development configuration in `etc/bounca/services.yaml`:

```yaml
psql:
  host: localhost
  dbname: bounca
  username: bounca
  password: changeit

django:
  debug: True
  secret_key: 'dev-secret-key-change-in-production'
  hosts:
    - localhost
    - 127.0.0.1
    - 192.168.1.100      # Your machine's IP address
    - dev-vm.local       # Or your hostname
```

### Frontend Configuration

The frontend uses `VUE_APP_ROOT_API` to configure API URLs. For development with nginx proxy:

**Important**: `front/.env` should use an empty string for relative URLs:
```
VUE_APP_ROOT_API = ''
```

This ensures the frontend makes requests to `/api/v1/...` which nginx proxies to Django, avoiding CORS issues.

**Note**: If you see CORS errors when logging in, check that `front/.env` has `VUE_APP_ROOT_API = ''` (not `http://localhost:8000`), then restart the Vue dev server.

## LAN Access

### Basic Setup
1. Find your machine's IP: `ip addr show | grep "inet "` or use `hostname`
2. Add IP or hostname to `etc/bounca/services.yaml` under `django.hosts`
3. Run frontend with: `npm run serve -- --host 0.0.0.0 --port 8081`
4. Access from other devices: `http://<your-ip-or-hostname>:8080`

**Note**: Host checking is disabled in the Vue dev server (`front/vue.config.js`) for LAN access convenience.

### Optional: Basic Authentication
For simple security on LAN:

```bash
# Generate password file
docker compose -f docker-compose.dev.yml exec nginx sh -c \
  "apk add apache2-utils && htpasswd -cb /etc/nginx/.htpasswd dev <password>"

# Uncomment auth lines in nginx/dev.conf:
# auth_basic "BounCA Development";
# auth_basic_user_file /etc/nginx/.htpasswd;

# Restart nginx
docker compose -f docker-compose.dev.yml restart nginx
```

### Security Notes
- Dev environment only - not for production
- Use strong password for basic auth
- Consider firewall rules: `sudo ufw allow from 192.168.1.0/24 to any port 8080`
- Database password 'changeit' is for development only - never use in production

## Podman Support

The dev environment works with both Docker and Podman:

```bash
# Use podman-compose instead of docker compose
podman-compose -f docker-compose.dev.yml up -d

# Or with podman directly
alias docker=podman
alias docker-compose='podman-compose'
```

**Compatibility notes**:
- Images use fully qualified names (`docker.io/library/...`) - works with both
- Configuration uses neutral hostname `dev-host` mapped to `host-gateway`
- No Docker-specific or Podman-specific features required

## Code Quality

```bash
# Python checks
make quality              # Run all checks
make black_fix            # Format code
make isort_fix            # Sort imports
make flake8              # Lint

# Frontend checks
cd front
npm run lint             # ESLint
```

## Testing

```bash
# Backend tests with coverage
./run-tests.sh

# Run checks
./run-checks-python.sh   # Backend
./run-checks-node.sh     # Frontend
```

## Database

```bash
# Create migrations
python manage.py makemigrations

# Apply migrations
make migrate

# Reset database
python manage.py flush
```

## Common Tasks

```bash
# Collect static files
make frontend_collect

# Generate Vue forms from Django models
make createvueforms

# Build frontend for production
cd front && npm run build

# Serve documentation
make website && make runwebsiteserver  # http://localhost:8090
```

## Project Structure

```
bounca/
├── api/                 # REST API endpoints
├── bounca/             # Django settings
├── certificate_engine/ # Certificate generation
├── x509_pki/           # PKI models
├── front/              # Vue.js frontend
│   ├── src/
│   │   ├── components/ # Vue components
│   │   ├── store/      # Vuex state
│   │   └── api/        # API client
│   └── package.json
├── etc/                # Config templates
├── manage.py           # Django CLI
└── Makefile           # Build targets
```

## API Development

API base URL: `http://localhost:8000/api/v1/`

### Interactive API Documentation

The API provides interactive documentation powered by drf-spectacular:

**Local Access:**
- **Swagger UI**: http://localhost:8000/api/v1/docs/
- **ReDoc**: http://localhost:8000/api/v1/redoc/
- **OpenAPI Schema**: http://localhost:8000/api/v1/schema/

**Remote Access (from LAN):**
- **Swagger UI**: http://192.168.6.97:8080/api/v1/docs/
- **ReDoc**: http://192.168.6.97:8080/api/v1/redoc/
- **OpenAPI Schema**: http://192.168.6.97:8080/api/v1/schema/

Replace `192.168.6.97` with your server's IP address.

**Features:**
  - Interactive API explorer with "Try it out" functionality
  - Test endpoints directly from your browser
  - Supports all three authentication methods
  - Download OpenAPI 3.0 schema for client code generation

### Key Endpoints

- `/api/v1/certificates` - Certificate CRUD
- `/api/v1/auth/login/` - Authentication
- `/api/v1/auth/registration/` - User registration
- `/api/v1/auth/tokens/` - API token management

### Generate Schema File

To download the OpenAPI schema for client generation:

```bash
source env/bin/activate
python manage.py spectacular --file schema.yml
```

## Troubleshooting

**CORS errors during login**: Check that `front/.env` has `VUE_APP_ROOT_API = ''` (empty string), not `http://localhost:8000`. After fixing, restart the Vue dev server.

**`/` not served**: Ensure you access via nginx at http://localhost:8080, not directly via backend/frontend ports

**Port already in use**:
- Backend: `LOCAL_SERVER_PORT=8001 make runserver`
- Frontend: `npm run serve -- --host 0.0.0.0 --port 8082`
- Nginx: Change `8080:80` in docker-compose.dev.yml

**Database connection error**: Ensure PostgreSQL is running and `services.yaml` has correct credentials

**Frontend build errors**: Delete `front/node_modules` and `npm install` again

**Migration conflicts**: `python manage.py migrate --fake` (use carefully)

**nginx connection refused**: Ensure both Django (8000) and Vue (8081) dev servers are running

## Production Build

```bash
# Build frontend
./build-front.sh

# Create distribution package
./build-package.sh  # Creates bounca.tar.gz
```
