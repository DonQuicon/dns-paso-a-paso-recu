#!/usr/bin/env bash
# Provision del cliente de pruebas (192.168.57.20)
set -e
export DEBIAN_FRONTEND=noninteractive

# dig y nslookup para las pruebas, y bind9utils para que test.sh pueda
# validar la sintaxis de los ficheros que hay en /vagrant/files
apt-get update -q
apt-get install -y -q dnsutils bind9utils
# named-checkconf comprueba que exista el "directory" de las options
mkdir -p /var/cache/bind

# El cliente usa nuestros DNS: primero ns1 y si falla ns2
cat > /etc/resolv.conf <<EOF
# DNS de la practica
search enrique.test
nameserver 192.168.57.10
nameserver 192.168.57.11
EOF

# Que dhclient no machaque el resolv.conf al renovar la IP
cat > /etc/dhcp/dhclient-enter-hooks.d/nodnsupdate <<'EOF'
make_resolv_conf() { :; }
EOF
