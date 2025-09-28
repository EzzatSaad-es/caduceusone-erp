#!/bin/bash
# ==============================
# CaduceusOne ERP Auto Setup Script
# Author: Ezzat Saad
# Purpose: Full auto setup for CaduceusOne ERP (WSL Ubuntu)
# ==============================

set -e  # Exit on error

echo "=== Starting CaduceusOne ERP Setup ==="

# ------------------------------
# Step 0: Precheck
# ------------------------------
echo "Checking WSL Ubuntu environment..."
if ! command -v lsb_release &> /dev/null; then
    echo "Error: This script must run inside WSL Ubuntu."
    exit 1
fi

# ------------------------------
# Step 1: Update & Install Dependencies
# ------------------------------
echo "Updating package list and installing dependencies..."
sudo apt update -y
sudo apt upgrade -y
sudo apt install -y python3.12-venv python3.12-dev python3.12-distutils \
                    python3-pip mariadb-server redis-server git curl build-essential

# Start MariaDB & Redis
sudo systemctl enable mariadb
sudo systemctl start mariadb
sudo systemctl enable redis-server
sudo systemctl start redis-server

# ------------------------------
# Step 2: Database Setup
# ------------------------------
DB_NAME="caduceusone"
DB_USER="root"
DB_PASS="root"

echo "Configuring MariaDB..."
sudo mysql -e "ALTER USER 'root'@'localhost' IDENTIFIED VIA mysql_native_password USING PASSWORD('$DB_PASS');"
sudo mysql -e "FLUSH PRIVILEGES;"
sudo mysql -e "CREATE DATABASE IF NOT EXISTS $DB_NAME;"
sudo mysql -e "GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'localhost' IDENTIFIED BY '$DB_PASS';"
sudo mysql -e "FLUSH PRIVILEGES;"

# ------------------------------
# Step 3: Bench & Frappe Setup
# ------------------------------
echo "Installing Bench CLI..."
sudo pip3 install frappe-bench

BENCH_DIR=~/frappe-bench
if [ ! -d "$BENCH_DIR" ]; then
    echo "Initializing Bench directory..."
    bench init frappe-bench --frappe-branch version-15
fi

cd $BENCH_DIR

# ------------------------------
# Step 4: Get ERPNext and CaduceusOne Healthcare App
# ------------------------------
echo "Fetching ERPNext..."
bench get-app https://github.com/frappe/erpnext --branch version-15

echo "Installing local CaduceusOne Healthcare App..."
bench get-app $HOME/caduceusone-erp/caduceusone_healthcare

# ------------------------------
# Step 5: Create Site
# ------------------------------
SITE_NAME="caduceusone.localhost"
ADMIN_PASS="admin"

echo "Creating site $SITE_NAME..."
bench new-site $SITE_NAME --mariadb-root-password $DB_PASS --admin-password $ADMIN_PASS --db-name $DB_NAME --db-password $DB_PASS

# Install apps
bench --site $SITE_NAME install-app erpnext
bench --site $SITE_NAME install-app caduceusone_healthcare

# ------------------------------
# Step 6: Build & Start Server
# ------------------------------
echo "Building frontend assets..."
bench build

echo "Starting Bench server..."
bench start &

echo "=== Setup Complete ==="
echo "Access CaduceusOne ERP at: http://$SITE_NAME:8000/app"
echo "Admin login: $ADMIN_PASS | Database user: $DB_USER / $DB_PASS"
