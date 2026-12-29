## Infrastructure

### Layers

- **Shared**:
  - A nat gateway in the first public subnet, one per stage, that the private subnets reach the internet and aws services other than s3 through. Its public ip, in the `nat_public_ips` output, is the address their traffic comes from, for allowlisting with outside services. While the first availability zone is down, the private subnets in every zone lose that egress.
