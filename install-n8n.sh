#!/bin/bash
# Script de instalación de n8n - Ejecución remota
# Este script se ejecuta en el VPS

set -e

echo "=========================================="
echo "🚀 INSTALACIÓN DE n8n - VPS n8n.tecnotactil.com"
echo "=========================================="
echo ""

# Variables
N8N_DIR="/root/n8n"
DOMAIN="n8n.tecnotactil.com"
ADMIN_PASSWORD="TuContraseñaN8n123!"
DB_PASSWORD="TuPasswordPostgres456!"
ENCRYPTION_KEY="ClaveEncriptacion32Caracteres123!"

echo "1️⃣ Actualizando sistema..."
apt-get update -qq
apt-get upgrade -y

echo "2️⃣ Instalando dependencias..."
apt-get install -y curl wget git unzip vim htop net-tools

echo "3️⃣ Instalando Docker..."
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" > /etc/apt/sources.list.d/docker.list
apt-get update -qq
apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
systemctl enable docker
systemctl start docker

echo "4️⃣ Creando estructura de directorios..."
mkdir -p $N8N_DIR/data $N8N_DIR/pgdata

echo "5️⃣ Configurando Docker Compose..."
cat > $N8N_DIR/docker-compose.yml << 'EOFCOMPOSE'
version: '3.8'

services:
  n8n:
    image: n8nio/n8n:latest
    container_name: n8n
    restart: always
    ports:
      - "127.0.0.1:5678:5678"
    volumes:
      - $N8N_DIR/data:/home/node/.n8n
    environment:
      - N8N_HOST=0.0.0.0
      - N8N_PORT=5678
      - N8N_PROTOCOL=https
      - WEBHOOK_URL=https://$DOMAIN/
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=admin
      - N8N_BASIC_AUTH_PASSWORD=$ADMIN_PASSWORD
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=n8n
      - DB_POSTGRESDB_USER=n8n
      - DB_POSTGRESDB_PASSWORD=$DB_PASSWORD
      - SMTP_HOST=smtp.ionos.it
      - SMTP_PORT=587
      - SMTP_USER=soporte@tecnotactil.com
      - SMTP_PASS=TuPasswordEmail789!
      - SMTP_SENDER=no-reply@tecnotactil.com
      - ENCRYPTION_KEY=$ENCRYPTION_KEY
    depends_on:
      - postgres
    networks:
      - n8n-network

  postgres:
    image: postgres:15-alpine
    container_name: n8n-postgres
    restart: always
    environment:
      - POSTGRES_USER=n8n
      - POSTGRES_PASSWORD=$DB_PASSWORD
      - POSTGRES_DB=n8n
    volumes:
      - $N8N_DIR/pgdata:/var/lib/postgresql/data
    networks:
      - n8n-network

networks:
  n8n-network:
    driver: bridge
EOFCOMPOSE

echo "6️⃣ Iniciando n8n con Docker..."
cd $N8N_DIR
docker compose up -d

echo "7️⃣ Instalando Nginx..."
apt-get install -y nginx
systemctl enable nginx
systemctl start nginx

echo "8️⃣ Configurando Nginx como proxy inverso..."
cat > /etc/nginx/sites-available/n8n << 'EOFNginx'
server {
    server_name $DOMAIN;
    listen 80;
    listen [::]:80;
    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl http2;
    listen [::]:443 ssl http2;
    server_name $DOMAIN;

    ssl_certificate /etc/letsencrypt/live/$DOMAIN/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/$DOMAIN/privkey.pem;
    ssl_session_timeout 1d;
    ssl_session_cache shared:SSL:50m;
    ssl_session_tickets off;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384;
    ssl_prefer_server_ciphers off;
    add_header Strict-Transport-Security "max-age=63072000" always;

    location / {
        proxy_pass http://127.0.0.1:5678;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        proxy_read_timeout 300s;
        proxy_connect_timeout 75s;
    }

    client_max_body_size 50M;
}
EOFNginx

ln -sf /etc/nginx/sites-available/n8n /etc/nginx/sites-enabled/
nginx -t
systemctl reload nginx

echo "9️⃣ Instalando Certbot SSL..."
apt-get install -y snapd
snap install --classic certbot
ln -sf /snap/bin/certbot /usr/bin/certbot

echo "🔟 Configurando SSL Let's Encrypt..."
certbot --nginx -d $DOMAIN --non-interactive --agree-tos -m soporte@tecnotactil.com || true

echo "1️⃣1️⃣ Configurando Firewall..."
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

echo "=========================================="
echo "✅ INSTALACIÓN COMPLETA"
echo "=========================================="
echo ""
echo "📋 INFORMACIÓN DE ACCESO:"
echo "   URL: https://$DOMAIN"
echo "   Usuario: admin"
echo "   Contraseña: $ADMIN_PASSWORD"
echo ""
echo "📁 ARCHIVOS:"
echo "   n8n: $N8N_DIR"
echo "   Logs: docker compose -f $N8N_DIR/docker-compose.yml logs -f"
echo ""
echo "🔄 COMANDOS ÚTILES:"
echo "   Reiniciar: cd $N8N_DIR && docker compose restart"
echo "   Ver logs: cd $N8N_DIR && docker compose logs -f n8n"
echo "   Detener: cd $N8N_DIR && docker compose down"
echo ""
