#!/usr/bin/env bash
# Instalacion de BIND9 (comun a ns1 y ns2)
set -e

# Sin preguntas interactivas durante apt
export DEBIAN_FRONTEND=noninteractive

apt-get update -q
# bind9 -> el servidor (named)
# bind9utils -> named-checkconf, named-checkzone, rndc...
# bind9-doc -> documentacion
# dnsutils -> dig y nslookup para hacer las pruebas
apt-get install -y -q bind9 bind9utils bind9-doc dnsutils

systemctl enable named
echo "BIND9 instalado en $(hostname)"
