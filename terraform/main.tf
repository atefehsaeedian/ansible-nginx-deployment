resource "virtualbox_vm" "ansible_nginx" {
  name       = "ansible-nginx-server"
  ova_source = abspath("${path.module}/images/ubuntu-24.04-server-cloudimg-amd64.ova")

  cpus   = 2
  memory = "2.0gib"

  os_type    = "Ubuntu_64"
  status     = "running"
  gui        = false
  boot_order = ["disk", "none", "none", "none"]

  graphics_controller = "vboxsvga"

  optical_disks = [
    abspath("${path.module}/images/seed.iso")
  ]

  network_adapter {
    type   = "nat"
    device = "IntelPro1000MTServer"

    port_forwarding {
      name       = "ssh"
      protocol   = "tcp"
      host_ip    = "127.0.0.1"
      host_port  = 2222
      guest_port = 22
    }

    port_forwarding {
      name       = "http"
      protocol   = "tcp"
      host_ip    = "127.0.0.1"
      host_port  = 8080
      guest_port = 80
    }
  }
}
