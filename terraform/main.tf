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
  user_data         = file("${path.module}/../cloud-init/bootstrap.sh")

  lifecycle {
    prevent_destroy = true
    # user_data only runs at first boot and changing it forces replacement.
    # Apply bootstrap changes to a running instance over SSH instead.
    ignore_changes = [user_data]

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
