# Microproyecto 1 — Consul + HAProxy + Artillery en Vagrant

**Asignatura:** Computación en la Nube  
**Universidad:** Universidad Autónoma de Occidente

---

## Descripción general

Este proyecto implementa un **service mesh** con Hashicorp Consul, balanceo de carga con HAProxy y pruebas de carga con Artillery, todo ejecutado en máquinas virtuales Vagrant sobre Ubuntu 22.04.

La arquitectura consiste en:

- **lb** (`192.168.100.10`): Servidor Consul (con UI), HAProxy (balanceador de carga)
- **web1** (`192.168.100.11`): 3 instancias del microservicio Node.js (puertos 3000, 3001, 3002) + agente Consul cliente
- **web2** (`192.168.100.12`): 3 instancias del microservicio Node.js (puertos 3000, 3001, 3002) + agente Consul cliente

---

## Estructura del proyecto

```
proyecto1/
├── Vagrantfile
├── README.md
└── scripts/
    ├── provision/
    │   ├── provision_consul_server.sh   ← Instala Consul server con UI en lb
    │   ├── provision_haproxy.sh         ← Instala y configura HAProxy en lb
    │   └── provision_app.sh             ← Instala Node.js, microservicios y Consul cliente en web1/web2
    └── testeo/
        └── test.yml                     ← Escenarios de prueba de carga con Artillery
```

---

## Requisitos previos

- [Vagrant](https://www.vagrantup.com/) instalado
- [VirtualBox](https://www.virtualbox.org/) instalado
- [Node.js](https://nodejs.org/) instalado en la máquina anfitriona (para Artillery)
- Conexión a internet durante el aprovisionamiento

---

## Levantar el entorno

Desde la carpeta raíz del proyecto:

```bash
vagrant up
```

Esto aprovisionará automáticamente las tres VMs. El proceso tarda entre 5 y 10 minutos la primera vez.

Para destruir y volver a levantar desde cero:

```bash
vagrant destroy -f
vagrant up
```

---

## URLs disponibles desde el navegador

| URL | Descripción |
|-----|-------------|
| `http://192.168.100.10` | Microservicio vía HAProxy (recarga para ver el balanceo) |
| `http://192.168.100.10:8404` | Panel de estadísticas HAProxy |
| `http://localhost:8404` | Panel HAProxy por puerto redirigido |
| `http://localhost:8500` | Consul UI |
| `http://localhost:8500/ui/dc1/services/mymicroservice/instances` | Instancias registradas en Consul |

---

## Comandos de verificación

### Desde la máquina anfitriona (Windows CMD)

```cmd
vagrant status

curl http://192.168.100.10
curl http://192.168.100.10
curl http://192.168.100.10

curl http://192.168.100.11:3000
curl http://192.168.100.11:3001
curl http://192.168.100.11:3002
curl http://192.168.100.12:3000
curl http://192.168.100.12:3001
curl http://192.168.100.12:3002
```

### Desde el servidor lb

```bash
vagrant ssh lb

sudo systemctl status consul
sudo systemctl status haproxy
consul members
consul catalog services
consul catalog nodes
dig @127.0.0.1 -p 8600 mymicroservice.service.consul SRV
sudo haproxy -c -f /etc/haproxy/haproxy.cfg
sudo tail -f /var/log/haproxy.log
```

### Desde web1

```bash
vagrant ssh web1

sudo systemctl status nodeapp-3000 nodeapp-3001 nodeapp-3002
sudo systemctl status consul
sudo ss -tulpn | grep -E ':3000|:3001|:3002'
curl http://localhost:3000/health
curl http://localhost:3001/health
curl http://localhost:3002/health
consul catalog services
```

### Desde web2

```bash
vagrant ssh web2

sudo systemctl status nodeapp-3000 nodeapp-3001 nodeapp-3002
sudo systemctl status consul
sudo ss -tulpn | grep -E ':3000|:3001|:3002'
curl http://localhost:3000/health
curl http://localhost:3001/health
curl http://localhost:3002/health
consul catalog services
```

---

## Pruebas de carga con Artillery

Desde la carpeta raíz del proyecto:

```bash
npx artillery run scripts/testeo/test.yml
```

El archivo `test.yml` define dos fases:

- **Fase de calentamiento:** 20 segundos, 5 usuarios por segundo
- **Fase de carga sostenida:** 40 segundos, 20 usuarios por segundo

---

## Demostrar la página de error 503

Para simular el caso en que no hay servidores disponibles, apagar todos los microservicios:

```bash
vagrant ssh web1
sudo systemctl stop nodeapp-3000 nodeapp-3001 nodeapp-3002
```

```bash
vagrant ssh web2
sudo systemctl stop nodeapp-3000 nodeapp-3001 nodeapp-3002
```

Luego visitar `http://192.168.100.10` en el navegador. HAProxy mostrará la página personalizada de error.

Para restaurar los servicios:

```bash
sudo systemctl start nodeapp-3000 nodeapp-3001 nodeapp-3002
```

---

## Descripción de los scripts de aprovisionamiento

### `provision_consul_server.sh`
Instala Consul en la VM `lb` y lo configura como **servidor** del datacenter `dc1` con la UI web habilitada en el puerto 8500.

### `provision_haproxy.sh`
Instala HAProxy en la VM `lb` y lo configura con 6 backends estáticos (3 por cada servidor web), health checks activos, balanceo round-robin y una página de error 503 personalizada.

### `provision_app.sh`
En cada VM web realiza lo siguiente:
- Instala Node.js 20 y clona el repositorio de la aplicación
- Crea 3 instancias del microservicio Express en los puertos 3000, 3001 y 3002 como servicios systemd
- Instala Consul y lo configura como **agente cliente** que se une al servidor en `192.168.100.10`
- Registra cada instancia como servicio en Consul con health check HTTP

---

## Arquitectura

```
Internet / Anfitrión
        │
        ▼
  HAProxy :80  ←── lb (192.168.100.10)  ←── Consul Server :8500
        │
        ├──► web1:3000  (192.168.100.11)  ─── Consul Agent
        ├──► web1:3001  (192.168.100.11)
        ├──► web1:3002  (192.168.100.11)
        ├──► web2:3000  (192.168.100.12)  ─── Consul Agent
        ├──► web2:3001  (192.168.100.12)
        └──► web2:3002  (192.168.100.12)
```

---

## Referencias

- [Hashicorp Consul Docs](https://www.consul.io/docs)
- [HAProxy Documentation](https://www.haproxy.org/)
- [Artillery Load Testing](https://www.artillery.io/)
- [Vagrant Documentation](https://www.vagrantup.com/docs)
