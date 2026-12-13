variable "name" {
  type    = string
  default = "cam-storage-ftp"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,28}[a-z0-9]$", var.name))
    error_message = "Use 3 to 30 lowercase letters, digits or hyphens, beginning with a letter and ending with a letter or digit."
  }
}

variable "aws_profile" {
  description = "Named AWS CLI profile for the deployment. Omit to use the standard AWS credential chain."
  type        = string
  default     = null

  validation {
    condition     = var.aws_profile == null ? true : trimspace(var.aws_profile) != ""
    error_message = "Supply a nonempty AWS profile name or omit aws_profile."
  }
}

variable "region" {
  description = "AWS region for the Lightsail deployment."
  type        = string
  default     = "eu-central-1"
}

variable "availability_zone" {
  description = "Lightsail availability zone in the selected region."
  type        = string
  default     = "eu-central-1a"
}

variable "blueprint_id" {
  type    = string
  default = "ubuntu_24_04"
}

variable "bundle_id" {
  type    = string
  default = "micro_3_0"
}

variable "ssh_public_key_path" {
  description = "Local OpenSSH public key file to import into Lightsail."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^ssh-(rsa|ed25519) [A-Za-z0-9+/=]+( .*)?$", trimspace(file(pathexpand(var.ssh_public_key_path)))))
    error_message = "Supply the path to an OpenSSH RSA or Ed25519 public key file."
  }
}

variable "admin_ssh_cidr" {
  description = "Trusted operator IPv4 CIDR, normally a single public address with /32."
  type        = string
  nullable    = false

  validation {
    condition = (
      can(cidrnetmask(var.admin_ssh_cidr)) &&
      try(tonumber(split("/", var.admin_ssh_cidr)[1]) > 0, false)
    )
    error_message = "Use a trusted IPv4 CIDR narrower than /0."
  }
}

variable "enable_ftp_ingress" {
  description = "Open camera ports after configuring the camera account and confirming the advertised IP."
  type        = bool
  default     = false
}

variable "enable_public_web" {
  description = "Open TCP 443 (public WebClient over HTTPS) and TCP 80 (Let's Encrypt HTTP-01) to any IPv4 source. WebAdmin stays tunnel-only."
  type        = bool
  default     = false
}

variable "ftp_source_cidrs" {
  description = "Camera source ranges. A dynamic 4G carrier often requires any IPv4 source."
  type        = set(string)
  default     = ["0.0.0.0/0"]

  validation {
    condition     = length(var.ftp_source_cidrs) > 0 && alltrue([for cidr in var.ftp_source_cidrs : can(cidrnetmask(cidr))])
    error_message = "Supply one or more valid IPv4 CIDRs."
  }
}

variable "pasv_start" {
  type    = number
  default = 50000

  validation {
    condition     = var.pasv_start >= 1024 && var.pasv_start <= 65535 && floor(var.pasv_start) == var.pasv_start
    error_message = "Use a whole TCP port number from 1024 to 65535."
  }
}

variable "pasv_end" {
  type    = number
  default = 50010

  validation {
    condition     = var.pasv_end >= var.pasv_start && var.pasv_end <= 65535 && floor(var.pasv_end) == var.pasv_end
    error_message = "Use a whole TCP port number at or above pasv_start, up to 65535."
  }
}

variable "budget_usd" {
  type    = number
  default = 15

  validation {
    condition     = var.budget_usd > 0
    error_message = "The monthly budget must be positive."
  }
}

variable "budget_email" {
  description = "Email address that receives account-wide AWS cost alerts."
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.budget_email))
    error_message = "Supply a valid AWS Budget email address."
  }
}

variable "enable_object_storage" {
  description = "Create a private S3 bucket for an optional migration. This adds usage-based charges."
  type        = bool
  default     = false
}
