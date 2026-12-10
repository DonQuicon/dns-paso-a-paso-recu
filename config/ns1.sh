#!/usr/bin/env bash
# Provision de ns1 (primario)
set -e

# Copia de seguridad del fichero original (solo la primera vez)
[ -f /etc/bind/named.conf.options.backup ] || cp /etc/bind/named.conf.options /etc/bind/named.conf.options.backup

# Solo IPv4
cp /vagrant/files/named /etc/default/named

# Opciones generales: ACL, forwarders, allow-transfer...
cp /vagrant/files/ns1/named.conf.options /etc/bind/named.conf.options

# Comprobamos la sintaxis antes de reiniciar
named-checkconf /etc/bind/named.conf

systemctl restart named
