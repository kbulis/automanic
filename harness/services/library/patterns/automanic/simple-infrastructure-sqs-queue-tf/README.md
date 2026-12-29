## Infrastructure

### Layers

- **$application**:
  - An sqs queue, `$queue`, for $purpose. Its name starts with `<project>-$application-<stage>-$queue-` and ends in a random suffix; read its url from the `queue_url_$queue` output rather than building it.

## Teardown

1. **Destroy the $application infrastructure**

   Destroying it deletes the `$queue` queue along with any messages still in it, so drain the queue first if they matter.
