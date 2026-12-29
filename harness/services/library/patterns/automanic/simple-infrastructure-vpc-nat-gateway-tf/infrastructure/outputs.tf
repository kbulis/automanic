output "nat_public_ips" {
  description = "Shared nat gateway public ips, for egress allowlisting"
  value       = [aws_eip.nat.public_ip]
}
