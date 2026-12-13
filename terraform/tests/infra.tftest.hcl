mock_provider "aws" {}

variables {
  admin_ssh_cidr      = "203.0.113.10/32"
  ssh_public_key_path = "tests/fixture.pub"
  budget_email        = "operator@example.com"
  # Pin toggles so a local terraform.tfvars cannot change the expectations.
  enable_ftp_ingress    = false
  enable_public_web     = false
  enable_object_storage = false
}

run "low_cost_default" {
  command = plan

  assert {
    condition     = aws_lightsail_instance.camera.bundle_id == "micro_3_0" && aws_lightsail_instance.camera.ip_address_type == "ipv4"
    error_message = "The default must use the USD 7 Lightsail IPv4 bundle."
  }

  assert {
    condition     = length(aws_s3_bucket.recordings) == 0 && aws_budgets_budget.monthly.limit_amount == "15"
    error_message = "The default must omit S3 and set a USD 15 budget alert."
  }

  assert {
    condition = length(aws_lightsail_instance_public_ports.camera.port_info) == 1 && alltrue([
      for rule in aws_lightsail_instance_public_ports.camera.port_info :
      rule.from_port == 22 && rule.to_port == 22 && contains(rule.cidrs, "203.0.113.10/32")
    ])
    error_message = "Before camera setup, only SSH from the operator CIDR should be open."
  }
}

run "camera_ports_only" {
  command = plan

  variables {
    enable_ftp_ingress = true
    pasv_start         = 51000
    pasv_end           = 51005
  }

  assert {
    condition     = toset([for r in aws_lightsail_instance_public_ports.camera.port_info : "${r.protocol}:${r.from_port}-${r.to_port}"]) == toset(["tcp:22-22", "tcp:21-21", "tcp:51000-51005"])
    error_message = "Opening FTP should add only the control port and configured passive range."
  }
}

run "public_web_ports" {
  command = plan

  variables {
    enable_public_web = true
  }

  assert {
    condition     = toset([for r in aws_lightsail_instance_public_ports.camera.port_info : "${r.protocol}:${r.from_port}-${r.to_port}"]) == toset(["tcp:22-22", "tcp:80-80", "tcp:443-443"])
    error_message = "The public WebClient should add only TCP 80 and 443, without FTP or admin ports."
  }
}

run "opt_in_private_storage" {
  command = plan

  variables {
    enable_object_storage = true
  }

  assert {
    condition = (
      aws_s3_bucket_public_access_block.recordings[0].block_public_policy &&
      aws_s3_bucket_public_access_block.recordings[0].restrict_public_buckets &&
      !aws_s3_bucket.recordings[0].force_destroy
    )
    error_message = "Opt-in storage should be private and prevent deleting a nonempty bucket."
  }
}
