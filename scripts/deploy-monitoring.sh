#!/usr/bin/env bash
# Deploy monitoring stack systemd services

set -euo pipefail

echo "=== Deploying Monitoring Stack ==="

# Deploy Uptime Kuma service
echo "Deploying Uptime Kuma service..."
sudo tee /etc/systemd/system/uptime-kuma.service > /dev/null << 'EOF'
[Unit]
Description=Uptime Kuma — self-hosted monitoring
After=network-online.target

[Service]
Type=simple
User=uptimekuma
WorkingDirectory=/opt/uptime-kuma
ExecStart=/usr/bin/node server/server.js
Restart=on-failure
RestartSec=5
Environment=NODE_ENV=production

[Install]
WantedBy=multi-user.target
EOF

# Deploy Pi-hole Exporter service
echo "Deploying Pi-hole Exporter service..."
sudo tee /etc/systemd/system/pihole-exporter.service > /dev/null << 'EOF'
[Unit]
Description=Pi-hole Prometheus Exporter
After=network-online.target pihole-FTL.service

[Service]
Type=simple
EnvironmentFile=/etc/pihole-exporter.env
ExecStart=/usr/local/bin/pihole_exporter \
  --pi_hole_hostname localhost \
  --pi_hole_port 80 \
  --pi_hole_password ${PIHOLE_PASSWORD} \
  --pi_hole_protocol http \
  --port 9617 \
  --bind_addr 127.0.0.1
Restart=on-failure
RestartSec=10
User=nobody

[Install]
WantedBy=multi-user.target
EOF

echo "Reloading systemd..."
sudo systemctl daemon-reload

echo "Enabling services..."
sudo systemctl enable uptime-kuma
sudo systemctl enable pihole-exporter

echo "=== Monitoring services deployed ==="
echo "Start with: sudo systemctl start uptime-kuma pihole-exporter"
