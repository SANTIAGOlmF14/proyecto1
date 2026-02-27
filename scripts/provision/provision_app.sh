#!/bin/bash
set -e

echo ">>> Instalando NodeJS, Consul Client y Microservicios"

sudo apt update -y
sudo apt install -y curl git wget unzip gnupg

# ── NodeJS 20 ──────────────────────────────────────────────────────────────────
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt install -y nodejs

# ── Repositorio Hashicorp ──────────────────────────────────────────────────────
if [ ! -f /usr/share/keyrings/hashicorp-archive-keyring.gpg ]; then
  wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor \
    | sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg >/dev/null
fi
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null
sudo apt update -y
sudo apt install -y consul

# ── Limpiar Consul anterior ────────────────────────────────────────────────────
sudo systemctl stop consul || true
sudo rm -rf /etc/consul.d/*
sudo mkdir -p /etc/consul.d

# ── Clonar / preparar webapp ───────────────────────────────────────────────────
cd /home/vagrant
sudo rm -rf webapp
git clone https://github.com/omondragon/consulService webapp
cd webapp
npm install express consul
sudo chown -R vagrant:vagrant /home/vagrant/webapp

# ── Variables del nodo ─────────────────────────────────────────────────────────
IP_VAL=$(hostname -I | awk '{print $2}')
NAME_VAL=$(hostname | tr '[:lower:]' '[:upper:]')

# ── index.js ──────────────────────────────────────────────────────────────────
sudo tee /home/vagrant/webapp/index.js >/dev/null <<EOF
const express = require('express');
const app = express();
const port = process.argv[2] || 3000;
const nodeName = "${NAME_VAL}";
const nodeIp   = "${IP_VAL}";

app.get('/', (req, res) => {
  res.send(\`
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <style>
        body { background:#eef2f3; font-family:sans-serif; text-align:center; padding-top:80px; }
        .card { background:white; max-width:450px; margin:auto; padding:40px;
                border-radius:20px; box-shadow:0 10px 25px rgba(0,0,0,0.1);
                border-top:12px solid #2ecc71; }
        h1 { color:#2c3e50; }
        .info { font-size:20px; color:#7f8c8d; margin:15px 0; }
        strong { color:#2ecc71; }
        .badge { background:#2ecc71; color:white; padding:6px 20px;
                 border-radius:50px; font-weight:bold; }
      </style>
    </head>
    <body>
      <div class="card">
        <h1>Microservicio Activo</h1>
        <div class="info">Respuesta desde: <strong>\${nodeName}</strong></div>
        <div class="info">IP del Nodo: <strong>\${nodeIp}</strong></div>
        <div class="info">Puerto: <strong>\${port}</strong></div>
        <br>
        <span class="badge">SISTEMA ONLINE</span>
      </div>
    </body>
    </html>
  \`);
});

app.get('/health', (req, res) => { res.status(200).send('OK'); });
app.listen(port, () => { console.log('Servidor en puerto ' + port); });
EOF

sudo chown vagrant:vagrant /home/vagrant/webapp/index.js

# ── Servicios systemd para cada puerto ────────────────────────────────────────
for PORT in 3000 3001 3002; do

sudo tee /etc/systemd/system/nodeapp-${PORT}.service >/dev/null <<SVCEOF
[Unit]
Description=NodeApp ${PORT}
After=network-online.target
# Garantiza arranque secuencial entre instancias
$([ "$PORT" = "3001" ] && echo "Requires=nodeapp-3000.service" && echo "After=nodeapp-3000.service")
$([ "$PORT" = "3002" ] && echo "Requires=nodeapp-3001.service" && echo "After=nodeapp-3001.service")

[Service]
ExecStart=/usr/bin/node /home/vagrant/webapp/index.js ${PORT}
Restart=on-failure
RestartSec=3
User=vagrant
WorkingDirectory=/home/vagrant/webapp

[Install]
WantedBy=multi-user.target
SVCEOF

# ── Registro de servicio en Consul ─────────────────────────────────────────────
sudo tee /etc/consul.d/service-${PORT}.json >/dev/null <<CONEOF
{
  "service": {
    "id":      "mymicroservice-$(hostname)-${PORT}",
    "name":    "mymicroservice",
    "address": "${IP_VAL}",
    "port":    ${PORT},
    "check": {
      "http":     "http://${IP_VAL}:${PORT}/health",
      "interval": "5s",
      "timeout":  "3s"
    }
  }
}
CONEOF

done

sudo systemctl daemon-reload

# Arranque secuencial explícito
for PORT in 3000 3001 3002; do
  sudo systemctl enable nodeapp-${PORT}
  sudo systemctl start nodeapp-${PORT}
  sleep 2
done

# ── Consul client ──────────────────────────────────────────────────────────────
sudo tee /etc/systemd/system/consul.service >/dev/null <<CSEOF
[Unit]
Description=Consul Client
After=network-online.target

[Service]
ExecStart=/usr/bin/consul agent \\
  -retry-join=192.168.100.10 \\
  -bind=${IP_VAL} \\
  -client=0.0.0.0 \\
  -data-dir=/tmp/consul \\
  -node=$(hostname) \\
  -config-dir=/etc/consul.d
Restart=always

[Install]
WantedBy=multi-user.target
CSEOF

sudo systemctl daemon-reload
sudo systemctl enable --now consul