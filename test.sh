#!/usr/bin/env bash
# Script de autocomprobacion de la practica DNS (enrique.test)
# Se lanza en la ultima provision de Vagrant, desde la maquina cliente.

NS1=192.168.57.10
NS2=192.168.57.11
FALLOS=0

# comprobar <descripcion> <resultado obtenido> <resultado esperado>
comprobar() {
  if [ "$2" == "$3" ]; then
    echo "[OK]    $1 -> $2"
  else
    echo "[FALLO] $1 -> obtenido '$2', esperado '$3'"
    FALLOS=$((FALLOS + 1))
  fi
}

echo "=== 1. Comprobacion de sintaxis de ficheros ==="
named-checkconf /vagrant/files/ns1/named.conf.options && echo "[OK]    named.conf.options ns1" || FALLOS=$((FALLOS + 1))
named-checkconf /vagrant/files/ns2/named.conf.options && echo "[OK]    named.conf.options ns2" || FALLOS=$((FALLOS + 1))
named-checkzone enrique.test /vagrant/files/ns1/enrique.test.dns > /dev/null && echo "[OK]    Zona directa" || FALLOS=$((FALLOS + 1))
named-checkzone 57.168.192.in-addr.arpa /vagrant/files/ns1/enrique.test.rev > /dev/null && echo "[OK]    Zona inversa" || FALLOS=$((FALLOS + 1))

# Las mismas pruebas contra el primario y contra el secundario
for SRV in $NS1 $NS2; do
  echo "=== 2. Resolucion directa en $SRV ==="
  comprobar "ns1.enrique.test"     "$(dig @$SRV ns1.enrique.test A +short)"     "192.168.57.10"
  comprobar "ns2.enrique.test"     "$(dig @$SRV ns2.enrique.test A +short)"     "192.168.57.11"
  comprobar "server1.enrique.test" "$(dig @$SRV server1.enrique.test A +short)" "192.168.57.100"
  comprobar "server2.enrique.test" "$(dig @$SRV server2.enrique.test A +short)" "192.168.57.101"
  comprobar "mail.enrique.test"    "$(dig @$SRV mail.enrique.test A +short)"    "192.168.57.102"
  comprobar "www (CNAME)"          "$(dig @$SRV www.enrique.test CNAME +short)" "server1.enrique.test."
  comprobar "MX enrique.test"      "$(dig @$SRV enrique.test MX +short)"        "10 mail.enrique.test."

  echo "=== 3. Resolucion inversa en $SRV ==="
  comprobar "192.168.57.10"  "$(dig @$SRV -x 192.168.57.10 +short)"  "ns1.enrique.test."
  comprobar "192.168.57.11"  "$(dig @$SRV -x 192.168.57.11 +short)"  "ns2.enrique.test."
  comprobar "192.168.57.100" "$(dig @$SRV -x 192.168.57.100 +short)" "server1.enrique.test."
  comprobar "192.168.57.101" "$(dig @$SRV -x 192.168.57.101 +short)" "server2.enrique.test."
  comprobar "192.168.57.102" "$(dig @$SRV -x 192.168.57.102 +short)" "mail.enrique.test."

  echo "=== 4. Reenvio de dominios externos en $SRV ==="
  if [ -n "$(dig @$SRV www.google.es A +short)" ]; then
    echo "[OK]    www.google.es resuelve a traves de 1.1.1.1"
  else
    echo "[FALLO] www.google.es no resuelve"
    FALLOS=$((FALLOS + 1))
  fi
done

echo "=== 5. Transferencia de zona desde el cliente (debe fallar) ==="
if dig @$NS1 enrique.test AXFR | grep -q "Transfer failed"; then
  echo "[OK]    AXFR denegado al cliente"
else
  echo "[FALLO] el cliente ha podido hacer AXFR"
  FALLOS=$((FALLOS + 1))
fi

echo
if [ $FALLOS -eq 0 ]; then
  echo "TODAS LAS PRUEBAS CORRECTAS"
else
  echo "HAY $FALLOS PRUEBAS FALLIDAS"
  exit 1
fi
