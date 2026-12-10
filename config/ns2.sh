#!/usr/bin/env bash
# Provision de ns2 (secundario)
set -e

# Copia de seguridad del fichero original (solo la primera vez)
[ -f /etc/bind/named.conf.options.backup ] || cp /etc/bind/named.conf.options /etc/bind/named.conf.options.backup

# Solo IPv4
cp /vagrant/files/named /etc/default/named

# Opciones generales: ACL, forwarders, allow-transfer none...
cp /vagrant/files/ns2/named.conf.options /etc/bind/named.conf.options

# Comprobamos la sintaxis antes de reiniciar
named-checkconf /etc/bind/named.conf

systemctl restart named
