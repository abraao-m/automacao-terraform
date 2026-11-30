terraform {
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.8.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}

# Imagem base do Debian (baixada uma única vez)
resource "libvirt_volume" "debian_base" {
  name   = "debian-12-base.qcow2"
  pool   = "default"
  source = "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2"
  format = "qcow2"
}

# ==================== VM 1 (Servidor iperf) ====================

resource "libvirt_volume" "disk_vm1" {
  name           = "vm1.qcow2"
  pool           = "default"
  base_volume_id = libvirt_volume.debian_base.id
}

resource "libvirt_cloudinit_disk" "init_vm1" {
  name      = "init-vm1.iso"
  pool      = "default"
  user_data = file("${path.module}/cloud_init.yaml")
}

resource "libvirt_domain" "vm1" {
  name      = "vm1"
  memory    = 1024
  vcpu      = 1
  cloudinit = libvirt_cloudinit_disk.init_vm1.id

  disk {
    volume_id = libvirt_volume.disk_vm1.id
  }

  network_interface {
    network_name   = "default"
    wait_for_lease = true
  }

  console {
    type        = "pty"
    target_type = "serial"
    target_port = "0"
  }
}

# ==================== VM 2 (Cliente iperf) ====================

resource "libvirt_volume" "disk_vm2" {
  name           = "vm2.qcow2"
  pool           = "default"
  base_volume_id = libvirt_volume.debian_base.id
}

resource "libvirt_cloudinit_disk" "init_vm2" {
  name      = "init-vm2.iso"
  pool      = "default"
  user_data = file("${path.module}/cloud_init.yaml")
}

resource "libvirt_domain" "vm2" {
  name      = "vm2"
  memory    = 1024
  vcpu      = 1
  cloudinit = libvirt_cloudinit_disk.init_vm2.id

  disk {
    volume_id = libvirt_volume.disk_vm2.id
  }

  network_interface {
    network_name   = "default"
    wait_for_lease = true
  }

  console {
    type        = "pty"
    target_type = "serial"
    target_port = "0"
  }
}

# ==================== Integração com Ansible ====================

# Cria o inventory.ini com os IPs reais das VMs
resource "local_file" "inventory" {
  filename = "${path.module}/inventory.ini"
  content  = <<-EOF
    [vms]
    vm1 ansible_host=${libvirt_domain.vm1.network_interface[0].addresses[0]}
    vm2 ansible_host=${libvirt_domain.vm2.network_interface[0].addresses[0]}

    [vms:vars]
    ansible_user=ifpb
    ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'
  EOF
}

# Executa o playbook automaticamente após criar as VMs
resource "terraform_data" "ansible" {
  depends_on = [local_file.inventory]

  triggers_replace = [
    local_file.inventory.content,
    filemd5("${path.module}/playbook.yaml")
  ]

  provisioner "local-exec" {
    command = "ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook -i ${path.module}/inventory.ini ${path.module}/playbook.yaml"
  }
}
