#!/bin/bash
set -e

echo ">>> Instalando Consul Server"
sudo apt update -y
sudo apt install -y wget curl unzip gnupg

if [ ! -f /usr/share/keyrings/hashicorp-archive-keyring.gpg ]; then
  wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor | sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg >/dev/null
fi
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null
sudo apt update -y
sudo apt install -y consul

sudo systemctl stop consul || true
sudo rm -rf /etc/consul.d/*
sudo mkdir -p /etc/consul.d
sudo mkdir -p /opt/consul

sudo tee /etc/consul.d/consul.hcl >/dev/null <<EOF
datacenter = "dc1"
node_name  = "consul-server"
server = true
bootstrap_expect = 1
data_dir = "/opt/consul"
bind_addr = "192.168.100.10"
client_addr = "0.0.0.0"

ui_config {
  enabled = true
}
EOF

sudo chown -R consul:consul /etc/consul.d
sudo chown -R consul:consul /opt/consul

sudo tee /etc/systemd/system/consul.service >/dev/null <<EOF
[Unit]
Description=Consul Server
After=network-online.target

[Service]
Type=simple
User=consul
Group=consul
ExecStart=/usr/bin/consul agent -config-dir=/etc/consul.d
Restart=always

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now consul