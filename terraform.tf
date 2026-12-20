terraform {
  required_providers {
    aws = {
      version = "~> 6.75.0"
    }
  }
  required_version = "~> 1.17.0"
}

provider "aws" {
  region  = "eu-central-1"
}

// getting ami

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}

// security group

resource "aws_security_group" "mc_security_group" {
  name        = "mc_security_group"
  description = "Allow port 25565"

  tags = var.mc_tags
}

resource "aws_vpc_security_group_ingress_rule" "mc_security_group_ingress" {
  security_group_id = aws_security_group.mc_security_group.id
  cidr_ipv4         = var.allowed_ipv4
  from_port         = 25565
  ip_protocol       = "tcp"
  to_port           = 25565
}

resource "aws_vpc_security_group_egress_rule" "mc_security_group_egress" {
  security_group_id = aws_security_group.mc_security_group.id
  cidr_ipv4         = var.allowed_ipv4
  ip_protocol       = "-1"
}

resource "aws_ebs_volume" "mc_ebs" {
  availability_zone = aws_instance.instance.availability_zone
  size = var.ebs_size_gb

  tags = var.mc_tags
}

#associating ebs with ec2

resource "aws_volume_attachment" "ebs_att" {
  device_name = "/dev/sdh"
  volume_id   = aws_ebs_volume.mc_ebs.id
  instance_id = aws_instance.instance.id
}

// elastic ip

resource "aws_eip" "instance_eip" {
  instance = aws_instance.instance.id
  domain   = "vpc"
  tags = var.mc_tags
}


//instance

resource "aws_instance" "instance" {
  ami = data.aws_ami.ubuntu.id
  instance_type = var.instance_type
  vpc_security_group_ids = [aws_security_group.mc_security_group.id]

  user_data = file("${path.module}/bootstrap.sh")  //installing minecraft

  tags = var.mc_tags
}




