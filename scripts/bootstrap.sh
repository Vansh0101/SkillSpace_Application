#!/usr/bin/env bash
set -Eeuo pipefail

export DEBIAN_FRONTEND=noninteractive

echo "Starting SkillSpace VM bootstrap"

if [[ "$EUID" -ne 0 ]]; then
    echo "Bootstrap must run as root"
    exit 1
fi

# Install required system packages
apt-get update

apt-get install -y \
    nginx \
    curl \
    unzip \
    zip \
    python3 \
    ca-certificates \
    gnupg \
    lsb-release \
    util-linux \
    apt-transport-https \
    prometheus \
    prometheus-node-exporter \
    prometheus-blackbox-exporter

# Install Azure CLI
if ! command -v az >/dev/null 2>&1; then

    install -d -m 0755 /etc/apt/keyrings

    curl -fsSL \
        https://packages.microsoft.com/keys/microsoft.asc \
        | gpg --dearmor --yes \
        -o /etc/apt/keyrings/microsoft.gpg

    chmod 644 /etc/apt/keyrings/microsoft.gpg

    AZ_DIST="$(lsb_release -cs)"
    ARCH="$(dpkg --print-architecture)"

    echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/azure-cli/ $AZ_DIST main" \
        > /etc/apt/sources.list.d/azure-cli.list

    apt-get update
    apt-get install -y azure-cli
fi

# Install Grafana
install -d -m 0755 /etc/apt/keyrings

curl -fsSL https://apt.grafana.com/gpg.key \
    | gpg --dearmor --yes \
    -o /etc/apt/keyrings/grafana.gpg

chmod 644 /etc/apt/keyrings/grafana.gpg

echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" \
    > /etc/apt/sources.list.d/grafana.list

apt-get update
apt-get install -y grafana

# Create application directories
install -d -m 0755 /var/www/skillspace
install -d -m 0755 /var/www/skillspace/releases

# Configure Nginx
cat > /etc/nginx/sites-available/skillspace <<'NGINX'
server {
    listen 127.0.0.1:80;
    server_name localhost;

    root /var/www/skillspace/current;
    index index.html;

    server_tokens off;

    location / {
        try_files $uri $uri/ =404;
    }

    location ~* \.json$ {
        add_header Cache-Control "no-store";
        try_files $uri =404;
    }
}
NGINX

rm -f /etc/nginx/sites-enabled/default

ln -sfn /etc/nginx/sites-available/skillspace \
    /etc/nginx/sites-enabled/skillspace

nginx -t

systemctl enable nginx
systemctl restart nginx

# Restrict Grafana to localhost
sed -i -E \
    's/^[;[:space:]]*http_addr[[:space:]]*=.*/http_addr = 127.0.0.1/' \
    /etc/grafana/grafana.ini

# Restrict monitoring services to localhost
cat > /etc/default/prometheus <<'EOF'
ARGS="--web.listen-address=127.0.0.1:9090"
EOF

cat > /etc/default/prometheus-node-exporter <<'EOF'
ARGS="--web.listen-address=127.0.0.1:9100"
EOF

cat > /etc/default/prometheus-blackbox-exporter <<'EOF'
ARGS="--config.file=/etc/prometheus/blackbox.yml --web.listen-address=127.0.0.1:9115"
EOF

# Install monitoring configuration
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

install -m 0644 "$PROJECT_DIR/monitoring/prometheus.yml" /etc/prometheus/prometheus.yml
install -m 0644 "$PROJECT_DIR/monitoring/alerts.yml" /etc/prometheus/alerts.yml
install -m 0644 "$PROJECT_DIR/monitoring/blackbox.yml" /etc/prometheus/blackbox.yml

# Validate Prometheus configuration
promtool check rules /etc/prometheus/alerts.yml
promtool check config /etc/prometheus/prometheus.yml

# Install Grafana provisioning
install -d -m 0755 /etc/grafana/provisioning/datasources
install -d -m 0755 /etc/grafana/provisioning/dashboards
install -d -m 0755 /var/lib/grafana/dashboards/skillspace

install -m 0644 "$PROJECT_DIR/monitoring/grafana/provisioning/datasources/prometheus.yml" /etc/grafana/provisioning/datasources/prometheus.yml

install -m 0644 "$PROJECT_DIR/monitoring/grafana/provisioning/dashboards/skillspace.yml" /etc/grafana/provisioning/dashboards/skillspace.yml

install -m 0644 "$PROJECT_DIR/monitoring/grafana/dashboards/skillspace-dashboard.json" /var/lib/grafana/dashboards/skillspace/skillspace-dashboard.json

# Enable and start monitoring services
systemctl daemon-reload

for SERVICE in \
    prometheus \
    prometheus-node-exporter \
    prometheus-blackbox-exporter \
    grafana-server
do
    systemctl enable "$SERVICE"
    systemctl restart "$SERVICE"
    systemctl is-active "$SERVICE"
done

# Verify installed software
nginx -v
az version
prometheus --version
python3 --version

echo "BOOTSTRAP_SUCCESS"
