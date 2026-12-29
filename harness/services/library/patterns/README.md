# Library Patterns

Container that unpacks the automanic pattern library into a shared working folder for autonomous agents to compose from.

## What it does

`library-patterns` carries the pattern library as an archive. When it runs, it writes the library to `automanic` in its working folder, `/working` by default, and exits:

- An existing `automanic` folder is overwritten: everything in it is deleted first, including your own changes, so it always matches the image
- An `automanic` that is a file, a link or a git checkout stops it with an error and is left alone
- It runs as root, giving the files to the working folder's owner, or as any other user that can write to the folder; keep to the same user on a volume, since another one can't delete what the first wrote

Agents start from `automanic/instructions.md`.

## Configuration

The container takes no arguments and reads no environment variables. To unpack somewhere other than `/working`, set the container's working folder (`working_dir` in docker compose, `workingDir` in kubernetes).

## Docker

Pull the latest release:

```bash
docker pull automanic/library-patterns:latest
```

Unpack the library into the current folder:

```bash
docker run --rm -v "$PWD:/working" automanic/library-patterns:latest
```

## Docker Compose with agents

Add this service entry, and have the service that reads the library wait for it to finish:

```yaml
services:

  library:
    image: automanic/library-patterns:latest
    volumes:
      - ./working:/working

  shell:
    image: automanic/shell-bash:latest
    depends_on:
      library:
        condition: service_completed_successfully
    ...
    volumes:
      - ./working:/working
      - ./working/automanic:/working/automanic:ro
```

The shell finds the library at `/working/automanic`, read-only, while the rest of `/working` stays writable.

`docker compose up` unpacks the library each time, and `docker compose run --rm library` unpacks it on its own.

## Kubernetes

Run it as an init container on the volume the pod's other containers share, so the library is in place before they start. As a regular container of a deployment, it would be restarted, and unpack again, each time it exits.

```yaml
spec:
  initContainers:
    - name: library
      image: automanic/library-patterns:latest
      volumeMounts:
        - name: working
          mountPath: /working
  containers:
    - name: shell
      image: automanic/shell-bash:latest
      volumeMounts:
        - name: working
          mountPath: /working
```

The shell then finds the library at `/working/automanic`.
