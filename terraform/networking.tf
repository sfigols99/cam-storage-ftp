resource "aws_lightsail_instance_public_ports" "camera" {
  instance_name = aws_lightsail_instance.camera.name

  port_info {
    protocol  = "tcp"
    from_port = 22
    to_port   = 22
    cidrs     = [var.admin_ssh_cidr]
  }

  dynamic "port_info" {
    for_each = var.enable_public_web ? {
      https = 443
      acme  = 80
    } : {}

    content {
      protocol  = "tcp"
      from_port = port_info.value
      to_port   = port_info.value
      cidrs     = ["0.0.0.0/0"]
    }
  }

  dynamic "port_info" {
    for_each = var.enable_ftp_ingress ? {
      control = { from = 21, to = 21 }
      passive = { from = var.pasv_start, to = var.pasv_end }
    } : {}

    content {
      protocol  = "tcp"
      from_port = port_info.value.from
      to_port   = port_info.value.to
      cidrs     = var.ftp_source_cidrs
    }
  }
}
