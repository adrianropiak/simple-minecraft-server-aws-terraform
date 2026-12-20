variable "instance_type" {
    type = string
}

variable "mc_tags" {
    type = map(string)
}

variable "allowed_ipv4" {
  type = string
}

variable "ebs_size_gb" {
  type = number
}