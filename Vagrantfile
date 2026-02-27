Vagrant.configure("2") do |config|
  config.vm.define "lb" do |lb|
    lb.vm.box = "bento/ubuntu-22.04"
    lb.vm.hostname = "lb"
    lb.vm.network "private_network", ip: "192.168.100.10"
    lb.vm.provision "shell", path: "scripts/provision/provision_consul_server.sh"
    lb.vm.provision "shell", path: "scripts/provision/provision_haproxy.sh"
    lb.vm.network "forwarded_port", guest: 8404, host: 8404
    lb.vm.network "forwarded_port", guest: 8500, host: 8500
    lb.vm.network "forwarded_port", guest: 80,   host: 8080
  end

  config.vm.define "web1" do |web1|
    web1.vm.box = "bento/ubuntu-22.04"
    web1.vm.hostname = "web1"
    web1.vm.network "private_network", ip: "192.168.100.11"
    web1.vm.provision "shell", path: "scripts/provision/provision_app.sh"
  end

  config.vm.define "web2" do |web2|
    web2.vm.box = "bento/ubuntu-22.04"
    web2.vm.hostname = "web2"
    web2.vm.network "private_network", ip: "192.168.100.12"
    web2.vm.provision "shell", path: "scripts/provision/provision_app.sh"
  end
end