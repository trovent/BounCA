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

## Docker and Podman Support

BounCA development and testing scripts work seamlessly with both Docker and Podman:

**Development environment:**
```bash
# Use docker compose or podman-compose
docker compose -f docker-compose.dev.yml up -d
# OR
podman-compose -f docker-compose.dev.yml up -d

# Or create aliases for convenience
alias docker=podman
alias docker-compose='podman-compose'
```

**Package testing:**
```bash
# test-deployment.sh automatically detects Docker or Podman
./test-deployment.sh
```

**Compatibility notes**:
- All scripts (`setup-dev.sh`, `test-deployment.sh`) auto-detect available runtime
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

**UserWarning deprecation messages during setup**: When running `setup-dev.sh`, you may see warnings like:
```
UserWarning: app_settings.USERNAME_REQUIRED is deprecated, use: app_settings.SIGNUP_FIELDS['username']['required']
UserWarning: app_settings.EMAIL_REQUIRED is deprecated, use: app_settings.SIGNUP_FIELDS['email']['required']
```
These warnings come from **dj-rest-auth 7.0.1**, not from BounCA's code. BounCA's configuration is already correct using `ACCOUNT_SIGNUP_FIELDS`. The dj-rest-auth library still uses deprecated django-allauth settings internally. These warnings are harmless and can be safely ignored. See: https://github.com/iMerica/dj-rest-auth/pull/711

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

## Testing Debian Package

BounCA provides a complete Debian package with integrated PostgreSQL, Nginx, and systemd services. Use the automated test script for rapid iteration during package development.

### Building the Debian Package

```bash
# Build the .deb package
dpkg-buildpackage -us -uc -b

# Package will be created in parent directory
# bounca_0.5.0-1_amd64.deb
```

### Automated Container Testing

The `test-deployment.sh` script provides a **deterministic, repeatable test environment** that:
- Automatically detects and uses Docker or Podman
- Builds a fresh container image on each run (no cached state)
- Installs the complete BounCA stack (PostgreSQL, Nginx, systemd)
- Configures database and creates admin user
- Exposes the application for LAN access

**Run the test:**

```bash
./test-deployment.sh
```

The script will automatically detect whether you have Docker or Podman installed and use the appropriate command.

**What it does:**

1. **Detect runtime**: Automatically detects Docker or Podman
2. **Cleanup**: Removes any existing test container and image (ensures clean state)
3. **Build**: Creates container image with your .deb package
4. **Initialize**: Sets up PostgreSQL database and bounca user
5. **Configure**: Copies and configures `/etc/bounca/services.yaml`
6. **Migrate**: Runs Django database migrations
7. **Create admin**: Creates superuser (username: `admin`, password: `admin`)
8. **Start services**: Launches PostgreSQL, BounCA, and Nginx
9. **Test**: Verifies HTTP access and displays access URLs

**Access the test instance:**

- Local: http://localhost:8080
- LAN: http://\<your-ip\>:8080 (shown in script output)
- Credentials: `admin` / `admin`

### Rapid Iteration Workflow

For quick package testing during development:

```bash
# 1. Make changes to code
# 2. Update upstream tarball
rm -f ../bounca_0.5.0.orig.tar.xz
git archive --format=tar --prefix=bounca-0.5.0/ HEAD | xz > ../bounca_0.5.0.orig.tar.xz

# 3. Rebuild package
debian/rules clean
dpkg-buildpackage -us -uc -b

# 4. Test in fresh container (fully deterministic)
./test-deployment.sh
```

**Why each run is deterministic:**
- Container image removal forces a complete rebuild (no cached layers)
- Fresh PostgreSQL database on each run
- Clean systemd state
- Works identically with Docker or Podman

### Debugging

The test script displays helpful commands at the end. Use `docker` or `podman` depending on your setup.

**View service logs:**
```bash
# BounCA application logs
<container-cmd> exec bounca-test-instance journalctl -u bounca -f

# Nginx access logs
<container-cmd> exec bounca-test-instance tail -f /var/log/nginx/bounca-access.log

# Nginx error logs
<container-cmd> exec bounca-test-instance tail -f /var/log/nginx/bounca-error.log

# PostgreSQL logs
<container-cmd> exec bounca-test-instance journalctl -u postgresql -f
```

**Interactive debugging:**
```bash
# Shell access
<container-cmd> exec -it bounca-test-instance bash

# Check service status
<container-cmd> exec bounca-test-instance systemctl status bounca
<container-cmd> exec bounca-test-instance systemctl status nginx
<container-cmd> exec bounca-test-instance systemctl status postgresql

# Restart services
<container-cmd> exec bounca-test-instance systemctl restart bounca

# Check Django configuration
<container-cmd> exec bounca-test-instance cat /etc/bounca/services.yaml
```

**Cleanup:**
```bash
# Stop and remove test container
<container-cmd> stop bounca-test-instance
<container-cmd> rm bounca-test-instance

# Also remove image
<container-cmd> rmi bounca-test
```

Replace `<container-cmd>` with `docker` or `podman` as appropriate.

### LAN Access Configuration

The test container maps ports for LAN access:
- Port 8080 (HTTP) → Container port 80
- Port 8443 (HTTPS) → Container port 443

**If LAN access doesn't work, check firewall:**

```bash
# Ubuntu/Debian with ufw
sudo ufw allow 8080/tcp

# RHEL/Fedora with firewalld
sudo firewall-cmd --add-port=8080/tcp --permanent
sudo firewall-cmd --reload
```

### Package Quality Checks

```bash
# Check for lintian errors
lintian bounca_0.5.0-1_amd64.deb

# Inspect package contents
dpkg-deb -c ../bounca_0.5.0-1_amd64.deb | less

# Check installed files
dpkg-deb -I ../bounca_0.5.0-1_amd64.deb

# Verify control information
dpkg-deb --info ../bounca_0.5.0-1_amd64.deb
```
