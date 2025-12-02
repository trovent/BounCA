"""
Build-time Django settings for Debian package creation.

This is a minimal, standalone settings module used during package build for
operations like collectstatic. It does not depend on services.yaml or any
runtime configuration files.
"""

import os

# BASE_DIR points to project root (this file is in debian/, so go up one level)
BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Minimal settings required for collectstatic
SECRET_KEY = os.environ.get("SECRET_KEY", "build-time-only-key")
DEBUG = False
ALLOWED_HOSTS = ["*"]

# Database (not used during collectstatic, but Django requires it)
DATABASES = {
    "default": {
        "ENGINE": "django.db.backends.sqlite3",
        "NAME": ":memory:",
    }
}

# Applications - needed to find static files from Django admin, DRF, etc.
INSTALLED_APPS = [
    "django.contrib.admin",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "rest_framework",
    "rest_framework.authtoken",
    "django_filters",
    "drf_spectacular",
]

# Static files configuration
STATIC_URL = "/static/"
STATIC_ROOT = os.environ.get("STATIC_ROOT", os.path.join(BASE_DIR, "static_collected"))

STATICFILES_FINDERS = [
    "django.contrib.staticfiles.finders.FileSystemFinder",
    "django.contrib.staticfiles.finders.AppDirectoriesFinder",
]

# Minimal logging - console only
LOGGING = {
    "version": 1,
    "disable_existing_loggers": False,
    "handlers": {
        "console": {
            "class": "logging.StreamHandler",
        },
    },
    "root": {
        "level": "INFO",
        "handlers": ["console"],
    },
}

# Minimal required settings
MIDDLEWARE = []
ROOT_URLCONF = "bounca.urls"
TEMPLATES = []
USE_TZ = True
