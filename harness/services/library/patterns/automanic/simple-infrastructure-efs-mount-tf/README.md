## Infrastructure

### Layers

- **$application**:
  - An efs volume, `$volume`, for $purpose, with a mount target in each private subnet; read the file system and access point from the `efs_file_system_id` and `efs_access_point_id` outputs, and the file system's dns name, which resolves only inside the vpc, from `efs_dns_name`, rather than looking them up. Clients mount it through its access point, which roots them at `/$volume` and acts as uid and gid 1000 whatever user they run as. The volume's policy refuses mounts that skip the access point, so nothing reaches above `/$volume`; another access point can be added to the volume's access list, `local.access_point_arns`. The volume accepts only encrypted connections from inside the vpc, on nfs port 2049, so a client's security group needs egress to it there.
  - Daily backups of the volume, kept for 35 days in the account's `aws/efs/automatic-backup-vault` vault. Restore from there to a new file system, or into this one, where the files land in an `aws-backup-restore_<timestamp>` directory at the file system's root, outside the access point's `/$volume`, until they're moved into it through an access point rooted at `/`, added to the access list for the move.

## Teardown

1. **Destroy the $application infrastructure**

   Destroying it deletes the `$volume` volume along with every file on it. Its backups stay in the `aws/efs/automatic-backup-vault` vault, billed as aws backup storage, until they expire after 35 days, but the latest can be up to a day old, so copy out the files that matter first, while you can still reach them.
