#!/bin/bash
set -e

echo ">>> Instalando HAProxy"
sudo apt update -y
sudo apt install -y haproxy

sudo mkdir -p /etc/haproxy/errors

sudo tee /etc/haproxy/errors/503.http >/dev/null <<'ERREOF'
HTTP/1.0 503 Service Unavailable
Cache-Control: no-cache
Connection: close
Content-Type: text/html

<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
body { background:#262626; color:#e5e5e5; font-family:sans-serif; text-align:center; padding-top:100px; }
.box { max-width:650px; margin:auto; padding:25px; border:2px solid #ff4d4d; border-radius:15px; background:#1b1b1b; }
h1 { color:#ff4d4d; font-size:30px; }
p  { font-size:18px; color:#aaa; }
</style>
</head>
<body>
<div class="box">
<h1>SISTEMA FUERA DE LINEA</h1>
<p>No hay servidores disponibles para procesar su solicitud.</p>
<p>Por favor, contacte al administrador o inicie las maquinas web.</p>
</div>
</body>
</html>
ERREOF

sudo tee /etc/haproxy/haproxy.cfg >/dev/null <<'CFGEOF'
global
    log /dev/log local0
    maxconn 4096

defaults
    log      global
    mode     http
    option   httplog
    option   forwardfor
    timeout  connect  5s
    timeout  client   50s
    timeout  server   50s
    errorfile 503 /etc/haproxy/errors/503.http

frontend http-in
    bind *:80
    default_backend web-backend

backend web-backend
    balance roundrobin
    option  httpchk GET /health
    http-check expect status 200

    server web1-3000 192.168.100.11:3000 check inter 3s fall 2 rise 2
    server web1-3001 192.168.100.11:3001 check inter 3s fall 2 rise 2
    server web1-3002 192.168.100.11:3002 check inter 3s fall 2 rise 2
    server web2-3000 192.168.100.12:3000 check inter 3s fall 2 rise 2
    server web2-3001 192.168.100.12:3001 check inter 3s fall 2 rise 2
    server web2-3002 192.168.100.12:3002 check inter 3s fall 2 rise 2

listen stats
    bind *:8404
    stats enable
    stats uri /
    stats refresh 2s
    stats show-legends
    stats show-node
CFGEOF

sudo systemctl enable haproxy
sudo systemctl restart haproxy