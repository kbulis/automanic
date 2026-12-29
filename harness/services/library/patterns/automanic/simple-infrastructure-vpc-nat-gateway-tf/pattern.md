## Summary
Terraform for internet egress from the base layer's private subnets: a nat gateway, one per stage, through which resources in the private subnets reach the internet and aws services other than s3, like eks nodes pulling images or a service calling an outside api. It is a facet of `simple-infrastructure-base-tf`: it depends on that pattern and adds a nat gateway, its elastic ip and the private route table's default route to the base infrastructure, with its part of the readme at the repo root. Compose it when the spec puts resources in the private subnets that make outbound connections; patterns for such resources depend on it.

## Structure
Compose this pattern once per repo. Its `infrastructure` directory is the base layer's, at the repo root, and its files add to that module, not to `infrastructure/global` or an application's: the elastic ip, the nat gateway and the route go in `main.tf`, its output in `outputs.tf`, and `variables.tf` declares the `var.project` it uses. That is the base layer's variable, so merge it into the base layer's declaration, keeping its validations. `main.tf` also declares the `local.stage` and `local.availability_zones` it reads, with the `local.zone_limit` and `data.aws_availability_zones.available` the zones are chosen from, exactly as the base layer declares them, so each merges into the base layer's declaration of the same name and the module keeps one of each. The resources also use the base layer's `aws_subnet.public`, `aws_internet_gateway.shared` and `aws_route_table.private` without declaring them again, so the base layer must be composed first.

A single nat gateway in the first public subnet serves every private subnet, through a default route on the base layer's private route table. One per availability zone survives a zone outage, at one nat gateway's cost per zone. The nat gateway depends on the internet gateway, since it can't send traffic out until the vpc has one; keep it. Traffic to s3 keeps going through the base layer's s3 gateway endpoint rather than the nat gateway, since the endpoint's route on the same table is more specific than the default route.

Its elastic ip and nat gateway are named `<project>-<stage>-nat` by their `Name` tags, as the base layer names its own resources. Neither name has to be unique, so they take no random suffix. The aws provider's default tags, set in the base layer, tag them like every other resource it creates. Keep the resource names `aws_eip.nat`, `aws_nat_gateway.shared` and `aws_route.private_nat`: stages applied before the nat gateway moved out of the base layer hold it under those names, and renaming them would replace it.

The nat gateway is billed by the hour and by the gigabyte it processes, including traffic to aws services other than s3, so a stage pays for it whether or not anything uses it. Compose it only where the spec needs it.

The nat gateway only gives the private subnets a route out. Security groups that terraform creates have no egress rules, so a resource using it still needs egress rules of its own in its security group, like https to `0.0.0.0/0`.

`outputs.tf` adds `nat_public_ips`, the nat gateway's public ips, so `apply` and `outputs` print them and applications read them from the base layer's state as `data.terraform_remote_state.shared.outputs.nat_public_ips`, for outside services that allowlist the addresses traffic comes from.

`README.md` is this pattern's contribution to the repo readme, written as the sections of the `simple-repo-mono` readme it fills in, after the base layer's contribution: the nat gateway and its public ip, added to the Shared layer under Layers.

## Adaptation
The following variables should be defined by spec and applied as string replacements:  
$project

Project is the base layer's, follow its rules and take the same value.
