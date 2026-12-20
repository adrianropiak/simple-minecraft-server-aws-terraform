output "minecraft_server_ip" {
  description = "public ip address"
  value = aws_eip.instance_eip.public_ip
}