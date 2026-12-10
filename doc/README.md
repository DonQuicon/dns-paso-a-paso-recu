# Configuración de un servidor DNS con BIND9

**Autor:** José Enrique Castillo Goñi · **Dominio:** `enrique.test` · **Red:** `192.168.57.0/24`

En esta práctica monto un DNS con BIND9 formado por un servidor **primario** (`ns1`) y un **secundario** (`ns2`) que recibe las zonas por transferencia. Todo se despliega automáticamente con Vagrant. Además he añadido una tercera máquina, `cliente`, para lanzar las pruebas desde un equipo que no es servidor y comprobar que la transferencia de zona le está prohibida.

## Índice

1. [Arquitectura](#1-arquitectura)
2. [Repositorio y estructura de carpetas](#2-repositorio-y-estructura-de-carpetas)
3. [Vagrantfile y arranque de las máquinas](#3-vagrantfile-y-arranque-de-las-máquinas)
4. [Instalación de BIND9](#4-instalación-de-bind9)
5. [Configuración de named.conf.options](#5-configuración-de-namedconfoptions)
6. [Zonas en el servidor primario ns1](#6-zonas-en-el-servidor-primario-ns1)
7. [Servidor secundario ns2 (slave)](#7-servidor-secundario-ns2-slave)
8. [Pruebas de resolución directa e inversa](#8-pruebas-de-resolución-directa-e-inversa)
9. [Pruebas de transferencia de zona](#9-pruebas-de-transferencia-de-zona)
10. [Script de autocomprobación test.sh](#10-script-de-autocomprobación-testsh)
11. [Despliegue desde cero](#11-despliegue-desde-cero)
12. [Cómo ejecutar la práctica](#12-cómo-ejecutar-la-práctica)

## 1. Arquitectura

| Máquina | IP | Función |
|---|---|---|
| ns1 | 192.168.57.10 | DNS primario (master) de `enrique.test` y de `57.168.192.in-addr.arpa` |
| ns2 | 192.168.57.11 | DNS secundario (slave), recibe las zonas de ns1 |
| cliente | 192.168.57.20 | Equipo de pruebas (dig, nslookup, test.sh) |

Registros de la zona:

| Nombre | Tipo | Valor |
|---|---|---|
| ns1.enrique.test | A | 192.168.57.10 |
| ns2.enrique.test | A | 192.168.57.11 |
| server1.enrique.test | A | 192.168.57.100 |
| server2.enrique.test | A | 192.168.57.101 |
| mail.enrique.test | A | 192.168.57.102 |
| www.enrique.test | CNAME | server1.enrique.test. |
| enrique.test | MX 10 | mail.enrique.test. |

Cada registro A tiene su PTR en la zona inversa. Los dos servidores reenvían a `1.1.1.1` las consultas de dominios que no son suyos. La transferencia de zona solo se permite a `ns2`.

## 2. Repositorio y estructura de carpetas

He creado el repositorio `dns-paso-a-paso-recu` en GitHub (al principio privado, como se ve en la captura, y después público para la entrega) con un `README.md` y un `.gitignore` que excluye la carpeta `.vagrant/`. También he añadido un `.gitattributes` para que los scripts y ficheros de configuración se guarden siempre con saltos de línea LF. Como trabajo desde Windows, si se colara un CRLF, bash y BIND fallarían dentro de Debian.

![Repositorio creado](img/01-repositorio.png)

Estructura final:

```text
dns-paso-a-paso-recu/
├── Vagrantfile          # definicion de ns1, ns2 y cliente
├── test.sh              # script de autocomprobacion
├── config/              # scripts de provision
│   ├── install-bind.sh
│   ├── ns1.sh
│   ├── ns2.sh
│   └── cliente.sh
├── files/               # ficheros que se copian dentro de las maquinas
│   ├── named            # /etc/default/named
│   ├── ns1/             # named.conf.options, named.conf.local y zonas
│   └── ns2/             # named.conf.options y named.conf.local
└── doc/
    ├── README.md        # este documento
    └── img/             # capturas
```

La idea es la misma que en clase: pruebo cada paso dentro de la máquina, copio el fichero bueno a `files/` y añado al script de `config/` el comando que lo vuelve a poner en su sitio (`cp /vagrant/files/... /etc/bind/...`). Así `vagrant up` deja todo montado sin tocar nada a mano.

## 3. Vagrantfile y arranque de las máquinas

Uso la caja `debian/bookworm64` (Debian 12), la de clase. Cada máquina tiene una tarjeta en la red privada `192.168.57.0/24`.

```ruby
# -*- mode: ruby -*-
# vi: set ft=ruby :
#
# Practica DNS (recuperacion) - José Enrique Castillo Goñi
# Dos servidores BIND9 en la red privada 192.168.57.0/24:
#   ns1 -> 192.168.57.10 (primario / master)
#   ns2 -> 192.168.57.11 (secundario / slave)
#   cliente -> 192.168.57.20 (solo para pruebas)

Vagrant.configure("2") do |config|
  # Debian 12 (bookworm), la caja que usamos en clase
  config.vm.box = "debian/bookworm64"

  # Con poca RAM van sobradas para BIND
  config.vm.provider "virtualbox" do |vb|
    vb.memory = 512
    vb.cpus = 1
  end

  # Servidor DNS primario
  config.vm.define "ns1" do |ns1|
    ns1.vm.hostname = "ns1"
    ns1.vm.network "private_network", ip: "192.168.57.10"
    ns1.vm.provision "shell", name: "install-bind", path: "config/install-bind.sh"
    ns1.vm.provision "shell", name: "config-ns1", path: "config/ns1.sh"
  end

  # Servidor DNS secundario
  config.vm.define "ns2" do |ns2|
    ns2.vm.hostname = "ns2"
    ns2.vm.network "private_network", ip: "192.168.57.11"
    ns2.vm.provision "shell", name: "install-bind", path: "config/install-bind.sh"
    ns2.vm.provision "shell", name: "config-ns2", path: "config/ns2.sh"
  end

  # Cliente de pruebas: consultas y comprobar que NO puede hacer AXFR
  config.vm.define "cliente" do |cliente|
    cliente.vm.hostname = "cliente"
    cliente.vm.network "private_network", ip: "192.168.57.20"
    cliente.vm.provider "virtualbox" do |vb|
      vb.memory = 256
    end
    cliente.vm.provision "shell", name: "config-cliente", path: "config/cliente.sh"
    # Ultima provision: el script de autocomprobacion
    cliente.vm.provision "shell", name: "test", inline: "bash /vagrant/test.sh"
  end
end
```

Arranco las máquinas con `vagrant up`:

![vagrant up](img/02-vagrant-up.png)

![vagrant status](img/02-vagrant-status.png)

## 4. Instalación de BIND9

La instalación es igual en los dos servidores, así que va en un único script, `config/install-bind.sh`. También instalo `dnsutils` para tener `dig` y `nslookup`.

```bash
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
```

Compruebo que los paquetes están instalados y que el servicio `named` está activo:

![BIND en ns1](img/03-bind-ns1.png)

![BIND en ns2](img/03-bind-ns2.png)

## 5. Configuración de named.conf.options

### 5.1. Solo IPv4

En clase solo usamos IPv4, así que se lo indico a BIND en `/etc/default/named` con la opción `-4`:

```bash
#
# run resolvconf?
RESOLVCONF=no

# startup options for the server
# -u bind -> named se ejecuta con el usuario bind, no como root
# -4      -> solo IPv4, en clase no usamos IPv6
OPTIONS="-u bind -4"
```

### 5.2. Opciones de ns1

Antes de modificar `named.conf.options` hago una copia de seguridad (`named.conf.options.backup`). Esto ya lo hace el script de provisión. Los puntos importantes son:

- **ACL `confiables`**: solo localhost y la red `192.168.57.0/24` pueden hacer consultas recursivas.
- **forwarders**: lo que no es de nuestras zonas se reenvía a `1.1.1.1`.
- **allow-transfer**: en ns1 solo se permite la transferencia a `192.168.57.11` (ns2).
- **listen-on**: escucha en `127.0.0.1` y en su IP de la red privada.

```c
// /etc/bind/named.conf.options  ->  ns1 (servidor PRIMARIO, 192.168.57.10)

// Lista de equipos de confianza: solo ellos pueden hacer consultas recursivas
acl confiables {
	127.0.0.1;
	192.168.57.0/24;	// nuestra red privada de Vagrant
};

options {
	// Directorio de trabajo de BIND (cache)
	directory "/var/cache/bind";

	// Lo que no sea de nuestras zonas se reenvia a Cloudflare
	forwarders {
		1.1.1.1;
	};

	// Transferencia de zona SOLO al secundario ns2
	allow-transfer { 192.168.57.11; };

	// Escuchamos en el puerto 53 de localhost y de la IP de la red privada
	listen-on port 53 { 127.0.0.1; 192.168.57.10; };

	// Recursion activada, pero solo para los equipos de la ACL
	recursion yes;
	allow-recursion { confiables; };

	// Validacion DNSSEC con las claves que trae BIND
	dnssec-validation auto;

	// No usamos IPv6
	// listen-on-v6 { any; };
};
```

### 5.3. Opciones de ns2

Es igual, pero escucha en `192.168.57.11` y tiene `allow-transfer { none; };`, porque el secundario no debe pasarle la zona a nadie.

```c
// /etc/bind/named.conf.options  ->  ns2 (servidor SECUNDARIO, 192.168.57.11)

// Lista de equipos de confianza: solo ellos pueden hacer consultas recursivas
acl confiables {
	127.0.0.1;
	192.168.57.0/24;	// nuestra red privada de Vagrant
};

options {
	// Directorio de trabajo de BIND (cache)
	directory "/var/cache/bind";

	// Igual que el primario, lo externo se reenvia a 1.1.1.1
	forwarders {
		1.1.1.1;
	};

	// El secundario no le pasa la zona a nadie
	allow-transfer { none; };

	// Escuchamos en el puerto 53 de localhost y de la IP de la red privada
	listen-on port 53 { 127.0.0.1; 192.168.57.11; };

	// Recursion activada, pero solo para los equipos de la ACL
	recursion yes;
	allow-recursion { confiables; };

	// Validacion DNSSEC con las claves que trae BIND
	dnssec-validation auto;

	// No usamos IPv6
	// listen-on-v6 { any; };
};
```

### 5.4. Comprobación

Paso `named-checkconf` y reinicio el servicio en los dos servidores. Con `ss` se ve que `named` solo escucha en IPv4 en las dos IPs configuradas:

![named-checkconf en ns1](img/04-options-ns1.png)

![named-checkconf en ns2](img/04-options-ns2.png)

## 6. Zonas en el servidor primario ns1

### 6.1. named.conf.local

Declaro las dos zonas como `master`. Con `notify` y `also-notify`, ns1 avisa a ns2 cada vez que cambia una zona, y `allow-transfer` también se repite en cada zona.

```c
//
// /etc/bind/named.conf.local  ->  ns1 (PRIMARIO)
// Aqui declaramos las zonas de las que ns1 es maestro
//

// Zona directa: nombre -> IP
zone "enrique.test" {
	type master;
	file "/var/lib/bind/enrique.test.dns";
	// Avisamos a ns2 cuando cambie la zona para que se la vuelva a pedir
	notify yes;
	also-notify { 192.168.57.11; };
	// Solo ns2 puede hacer la transferencia (AXFR)
	allow-transfer { 192.168.57.11; };
};

// Zona inversa: IP -> nombre (red 192.168.57.0/24)
zone "57.168.192.in-addr.arpa" {
	type master;
	file "/var/lib/bind/enrique.test.rev";
	notify yes;
	also-notify { 192.168.57.11; };
	allow-transfer { 192.168.57.11; };
};
```

### 6.2. Zona directa: enrique.test.dns

Uso como serial el formato `AAAAMMDD + versión`. Hay dos registros NS (ns1 y ns2), el MX con prioridad 10, los A y el CNAME de `www`.

```text
;
; Zona directa enrique.test  (/var/lib/bind/enrique.test.dns en ns1)
;
$TTL	86400
@	IN	SOA	ns1.enrique.test. admin.enrique.test. (
		2026121001	; Serial (AAAAMMDD + version)
		3600		; Refresh: cada cuanto ns2 comprueba si hay cambios
		1800		; Retry: si falla, reintenta a los 30 min
		604800		; Expire: ns2 deja de responder si en 1 semana no contacta con ns1
		86400 )		; Negative Cache TTL
;
; Servidores de nombres de la zona
@	IN	NS	ns1.enrique.test.
@	IN	NS	ns2.enrique.test.

; Servidor de correo del dominio (prioridad 10)
@	IN	MX	10	mail.enrique.test.

; Registros A
ns1	IN	A	192.168.57.10
ns2	IN	A	192.168.57.11
server1	IN	A	192.168.57.100
server2	IN	A	192.168.57.101
mail	IN	A	192.168.57.102

; Alias: www es server1
www	IN	CNAME	server1.enrique.test.
```

### 6.3. Zona inversa: enrique.test.rev

```text
;
; Zona inversa 57.168.192.in-addr.arpa  (/var/lib/bind/enrique.test.rev en ns1)
;
$TTL	86400
@	IN	SOA	ns1.enrique.test. admin.enrique.test. (
		2026121001	; Serial (AAAAMMDD + version)
		3600		; Refresh
		1800		; Retry
		604800		; Expire
		86400 )		; Negative Cache TTL
;
; Servidores de nombres
@	IN	NS	ns1.enrique.test.
@	IN	NS	ns2.enrique.test.

; Registros PTR: ultimo octeto de la IP -> nombre completo
10	IN	PTR	ns1.enrique.test.
11	IN	PTR	ns2.enrique.test.
100	IN	PTR	server1.enrique.test.
101	IN	PTR	server2.enrique.test.
102	IN	PTR	mail.enrique.test.
```

### 6.4. Script de provisión de ns1

```bash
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
```

### 6.5. Validación con named-checkzone

Las dos zonas dan `OK` y en el log de `named` aparece que se han cargado con el serial `2026121001`:

![named-checkzone](img/05-checkzone-ns1.png)

## 7. Servidor secundario ns2 (slave)

En ns2 las zonas se declaran como `slave` y se indica el maestro (`192.168.57.10`). Los ficheros de zona **no se copian**: ns2 los descarga de ns1 por transferencia de zona. He añadido `masterfile-format text;` para que la copia se guarde en texto y se pueda leer, porque BIND 9.18 la guarda por defecto en formato binario.

```c
//
// /etc/bind/named.conf.local  ->  ns2 (SECUNDARIO)
// ns2 no tiene los ficheros de zona, se los pide a ns1 (192.168.57.10)
//

// Zona directa, copia del maestro
zone "enrique.test" {
	type slave;
	file "/var/lib/bind/enrique.test.dns";
	masters { 192.168.57.10; };
	// Guardamos la copia en texto para poder leerla (por defecto es binario)
	masterfile-format text;
};

// Zona inversa, copia del maestro
zone "57.168.192.in-addr.arpa" {
	type slave;
	file "/var/lib/bind/enrique.test.rev";
	masters { 192.168.57.10; };
	masterfile-format text;
};
```

```bash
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
```

Tras reiniciar `named` en ns2, los dos ficheros aparecen solos en `/var/lib/bind/` con el mismo contenido y serial que en ns1:

![Zonas recibidas en ns2](img/06-ns2-zonas-recibidas.png)

## 8. Pruebas de resolución directa e inversa

Todas las pruebas se lanzan desde la máquina `cliente` (192.168.57.20). Su provisión instala `dig`/`nslookup` y configura ns1 y ns2 como servidores DNS:

```bash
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
```

### 8.1. Consulta completa con dig

Respuesta de ns1 para `server1.enrique.test`. Aparece el flag `aa` (respuesta autoritativa) y el servidor que responde es `192.168.57.10`:

![dig server1 completo](img/07-dig-server1-completo.png)

### 8.2. Todos los registros A, el CNAME y el MX

Contra el primario (ns1):

![dig directa ns1](img/07-dig-directa-ns1.png)

Las mismas consultas contra el secundario (ns2) dan las mismas respuestas, lo que demuestra que la copia de la zona es correcta:

![dig directa ns2](img/07-dig-directa-ns2.png)

### 8.3. Resolución inversa (PTR)

![dig inversa](img/07-dig-inversa.png)

### 8.4. Pruebas con nslookup

Resolución A usando el `resolv.conf` del cliente, CNAME contra ns2, MX contra ns1 e inversa de la IP de `mail`:

![nslookup](img/07-nslookup.png)

### 8.5. Reenvío de dominios externos a 1.1.1.1

Un dominio que no es nuestro (`www.google.es`) se resuelve a través del forwarder, tanto en ns1 como en ns2:

![Reenvío externo](img/07-reenvio-externo.png)

### 8.6. Flag aa (Authoritative Answer)

![Flag aa](img/07-flag-aa.png)

La primera consulta (`server1.enrique.test`) lleva el flag `aa` porque ns1 es el servidor autoritativo de esa zona. La segunda (`www.google.es`) no lo lleva porque la respuesta viene reenviada desde 1.1.1.1 y ns1 no tiene autoridad sobre ese dominio.

## 9. Pruebas de transferencia de zona

### 9.1. Logs del sistema

Para que se vea en los logs, fuerzo una nueva transferencia desde ns2 con `rndc retransfer` y miro el journal de `named` en los dos servidores.

En **ns1** se ven las peticiones AXFR de `192.168.57.11` (ns2) servidas correctamente (`AXFR started` / `AXFR ended`), y al final la petición denegada del cliente (`192.168.57.20 ... denied`):

![Log de ns1](img/08-log-transferencia-ns1.png)

En **ns2** aparece la transferencia de las dos zonas desde `192.168.57.10` con `Transfer status: success`:

![Log de ns2](img/08-log-transferencia-ns2.png)

### 9.2. Petición AXFR desde el secundario

Desde ns2 (`192.168.57.11`), `dig @192.168.57.10 enrique.test AXFR` devuelve la zona completa:

![AXFR desde ns2](img/08-axfr-desde-ns2.png)

### 9.3. La misma petición desde otra máquina de la red falla

Desde `cliente` (`192.168.57.20`), que está en la misma red, la misma petición da `Transfer failed`, tanto contra ns1 (solo permite a ns2) como contra ns2 (`allow-transfer { none; }`):

![AXFR desde cliente](img/08-axfr-desde-cliente.png)

En el log de ns1 queda registrado el rechazo:

![AXFR denegado en el log](img/08-log-axfr-denegado.png)

## 10. Script de autocomprobación test.sh

`test.sh` está en la raíz del repositorio y se ejecuta en la **última provisión** de Vagrant (la del cliente). Primero comprueba la sintaxis de los ficheros con `named-checkconf` y `named-checkzone`. Después comprueba cada registro contra ns1 y ns2, comparándolo con el valor esperado, el reenvío externo y que el AXFR desde el cliente esté denegado. Si algo falla, termina con código de error y `vagrant up` lo muestra como fallido.

```bash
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
```

Línea del `Vagrantfile` que lo lanza:

```ruby
cliente.vm.provision "shell", name: "test", inline: "bash /vagrant/test.sh"
```

![Ejecución de test.sh](img/09-test-sh.png)

## 11. Despliegue desde cero

Para comprobar que la automatización funciona sin pasos a mano, he destruido las tres máquinas y las he vuelto a crear con `vagrant destroy -f; vagrant up`. Al final del despliegue, `test.sh` muestra todas las pruebas correctas:

![Despliegue limpio](img/10-despliegue-limpio.png)

Las tres máquinas quedan funcionando:

![vagrant status final](img/10-vagrant-status-final.png)

## 12. Cómo ejecutar la práctica

```bash
# Descomprimir el zip (o clonar el repositorio) y desde la carpeta:
vagrant up

# Volver a pasar las pruebas cuando se quiera:
vagrant provision cliente --provision-with test

# Entrar en una maquina
vagrant ssh ns1
```

> Antes de probar desde el anfitrión, conviene revisar que no haya entradas de estos nombres en `C:\Windows\System32\drivers\etc\hosts`. Si las hay, se resuelven desde ese fichero y no desde el DNS.
