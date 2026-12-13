resource "aws_lightsail_key_pair" "operator" {
  name       = "${var.name}-ssh"
  public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
}

resource "aws_lightsail_instance" "camera" {
  name              = var.name
  availability_zone = var.availability_zone
  blueprint_id      = var.blueprint_id
  bundle_id         = var.bundle_id
  ip_address_type   = "ipv4"
  key_pair_name     = aws_lightsail_key_pair.operator.name
  user_data         = file("${path.module}/../cloud-init/cloud-init.yaml")

  lifecycle {
    prevent_destroy = true

    precondition {
      condition     = startswith(var.availability_zone, var.region)
      error_message = "The availability zone must belong to the Lightsail region."
    }
  }
}

resource "aws_lightsail_static_ip" "camera" {
  name = "${var.name}-ip"
}

resource "aws_lightsail_static_ip_attachment" "camera" {
  static_ip_name = aws_lightsail_static_ip.camera.name
  instance_name  = aws_lightsail_instance.camera.name
}
