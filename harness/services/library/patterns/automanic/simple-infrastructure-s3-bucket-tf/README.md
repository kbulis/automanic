## Infrastructure

### Layers

- **$application**:
  - An s3 bucket, `$bucket`, for $purpose. Its name starts with `<project>-$application-<stage>-$bucket-` and ends in a random suffix, since bucket names are global across aws; read it from the `bucket_name_$bucket` output rather than spelling it out.

## Teardown

1. **Destroy the $application infrastructure**

   Destroying it deletes the `$bucket` bucket with every object in it, so copy out the objects that matter first.
