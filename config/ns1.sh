#!/usr/bin/env bash
# Provision de ns1 (primario)
set -e

# Copia de seguridad del fichero original (solo la primera vez)
[ -f /etc/bind/named.conf.options.backup ] || cp /etc/bind/named.conf.options /etc/bind/named.conf.options.backup

# Solo IPv4
cp /vagrant/files/named /etc/default/named

# Opciones generales: ACL, forwarders, allow-transfer...
cp /vagrant/files/ns1/named.conf.options /etc/bind/named.conf.options

# Declaracion de las zonas (directa e inversa) como master
cp /vagrant/files/ns1/named.conf.local /etc/bind/named.conf.local

# Ficheros de zona. Van en /var/lib/bind porque bind tiene permiso de escritura ahi
cp /vagrant/files/ns1/enrique.test.dns /var/lib/bind/enrique.test.dns
cp /vagrant/files/ns1/enrique.test.rev /var/lib/bind/enrique.test.rev
chown bind:bind /var/lib/bind/enrique.test.*

# Comprobamos la sintaxis antes de reiniciar
named-checkconf /etc/bind/named.conf
named-checkzone enrique.test /var/lib/bind/enrique.test.dns
named-checkzone 57.168.192.in-addr.arpa /var/lib/bind/enrique.test.rev

systemctl restart named
