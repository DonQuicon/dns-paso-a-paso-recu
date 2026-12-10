#!/usr/bin/env bash
# Provision de ns2 (secundario)
set -e

# Copia de seguridad del fichero original (solo la primera vez)
[ -f /etc/bind/named.conf.options.backup ] || cp /etc/bind/named.conf.options /etc/bind/named.conf.options.backup

# Solo IPv4
cp /vagrant/files/named /etc/default/named

# Opciones generales: ACL, forwarders, allow-transfer none...
cp /vagrant/files/ns2/named.conf.options /etc/bind/named.conf.options

# Zonas como slave: los ficheros los descarga de ns1, no se copian
cp /vagrant/files/ns2/named.conf.local /etc/bind/named.conf.local

# Comprobamos la sintaxis antes de reiniciar
named-checkconf /etc/bind/named.conf

systemctl restart named

# Esperamos un poco a que llegue la transferencia desde ns1
for i in $(seq 1 15); do
  [ -f /var/lib/bind/enrique.test.dns ] && [ -f /var/lib/bind/enrique.test.rev ] && break
  sleep 2
done
ls -l /var/lib/bind/
