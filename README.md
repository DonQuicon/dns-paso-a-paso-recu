# Configuración de un servidor DNS con BIND9

Práctica de recuperación: servidor DNS primario y secundario con BIND9 desplegados con Vagrant
en la red `192.168.57.0/24`, usando el dominio `enrique.test`.

**Autor:** José Enrique Castillo Goñi ([DonQuicon](https://github.com/DonQuicon))

## Máquinas

| Máquina | IP | Función |
|---|---|---|
| ns1 | 192.168.57.10 | DNS primario (master) |
| ns2 | 192.168.57.11 | DNS secundario (slave) |
| cliente | 192.168.57.20 | Pruebas |

## Uso

```bash
vagrant up
```

Al terminar, la última provisión ejecuta `test.sh` en el cliente y muestra el resultado de todas las pruebas.

## Documentación

La memoria completa con todos los pasos y capturas está en [doc/README.md](doc/README.md).
