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
