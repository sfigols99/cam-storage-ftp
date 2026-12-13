output "public_ip" {
  value = aws_lightsail_static_ip.camera.ip_address
}

output "ssh" {
  value = "ssh ubuntu@${aws_lightsail_static_ip.camera.ip_address}"
}

output "admin_tunnel" {
  value = "ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:8088:127.0.0.1:8088 -L 127.0.0.1:2222:127.0.0.1:2222 ubuntu@${aws_lightsail_static_ip.camera.ip_address}"
}

output "object_storage_bucket" {
  value = one(aws_s3_bucket.recordings[*].bucket)
}
