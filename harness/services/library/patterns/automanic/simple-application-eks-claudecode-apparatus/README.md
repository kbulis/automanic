## Layout

- `$application/docker-compose.yaml` also runs the $application platform's published orchestrator, feedback, shell and analyze images locally, keeping the shared working folder in `$application/working`, ignored by git. It unpacks the published pattern library to `$application/working/automanic` first.
- `$application/infrastructure/charts/services` also deploys the same services to the stage's eks cluster, through the `secrets`, `orchestrator` and `workingspace` charts beside it.

## Prerequisites

- For the $application application:
  - A claude code oauth token (`CLAUDE_CODE_OAUTH_TOKEN`), from `claude setup-token`, which the orchestrator runs the agent with.
  - A discord bot token (`DISCORD_BOT_KEY`), and the id of the channel the feedback service posts to and reads replies from (`DISCORD_CHANNEL`).

## Getting Started

1. **Set up `$application/.env`.**

   Add the platform's settings: `CLAUDE_CODE_OAUTH_TOKEN`, `DISCORD_BOT_KEY`, `DISCORD_CHANNEL` and `POSTING_AS_NAME`, and `CLAUDE_MODEL` to override the orchestrator's default model. `$application/.env.example` lists them with sample values, and a variable set in the shell takes the place of the file's.

2. **Run the $application platform locally**, to try it before deploying:

   ```sh
   cd $application
   mkdir -p working
   docker compose up --detach orchestrator feedback shell analyze
   docker compose logs --follow orchestrator feedback shell analyze
   docker compose down
   ```

   Create `working` yourself, as above, before the first start: on linux docker would create it as root, and shell and analyze, which run as uid 1000, usually your own user's, couldn't write to it.

   The services listen on ports 7000 to 7003, and the agent takes its prompts from the discord channel. Every post there, reply or not, continues one conversation, which starts over when the feedback service restarts, as on each publish to the cluster. It also starts over when the orchestrator's container is replaced, as by `docker compose down`, since the agent's home, with its sessions, is kept in the container. Name the four services, since a bare `up` would also start the `deploy` service, which exits without a command. `library` runs without being named, since shell waits for it: each start unpacks the pattern library to `working/automanic` again, overwriting anything changed there, and `library` then exits.

## Applications

The $application application bootstraps an autonomous coding cluster you control: you direct its agent from discord, through the feedback service, and it works on other projects' repos in the shared working folder, locally or on the stage's eks cluster, in your own aws account. Its orchestrator runs claude code headless and reaches the agent's tools through the services that register with it:

- feedback, for asking and hearing back from people in discord;
- shell, for running commands in the shared working folder, `/working`;
- analyze, for building and querying code graphs of what's there.

They run from the images published as `automanic/orchestrator-claudecode`, `automanic/feedback-discord`, `automanic/shell-bash` and `automanic/analyze-graph`, at version 0.7.0, pulled again on every start, locally and on the cluster.

The agent also has the automanic pattern library to compose projects from, locally and on the cluster. The `automanic/library-patterns` image, at the same version, unpacks it to `/working/automanic` before shell starts, replacing the copy already there, and shell has it read-only. Direct the agent to `/working/automanic/instructions.md` to use it.

On the cluster, the orchestrator runs in one pod and feedback, shell and analyze in another, `workingspace`, which waits for the orchestrator to answer before starting them, since each registers with it once, when it starts. Each release in a stage has a directory of its own on the `releases` efs volume, named for its `NAMESPACE`, so releases don't see each other's files, and one published again with the same `NAMESPACE` finds them as it left them. Shell and analyze share its `working` folder, as `/working`, with the release's own copy of the pattern library in it. The orchestrator keeps the agent's home, `/home/service`, in that folder too, so claude code's sessions, settings and memory outlive its pod, and the agent can read them through shell, at `/working/agent`, but not change them there. A conversation carries on when only the orchestrator's pod is replaced, but a publish that replaces both pods begins a new one, since feedback keeps the current conversation in memory; the earlier sessions stay in the home.

## Deployment

### Deploying Applications

1. **Publish the `services` chart**

   ```sh
   cd $application
   NAMESPACE="dev" DEPLOY_DETAILS="local deployment $(date '+%Y-%m-%d %H:%M:%S')" IMAGE_TAG="local" docker compose run --rm deploy publish /infrastructure dev $project $application services
   ```

   `publish` reads the platform's settings from `$application/.env` or the shell, as `up` does, creates the `services-providers` secret from them, and refuses to publish while any but `CLAUDE_MODEL` is empty. `DEPLOY_DETAILS` annotates both pods, so a new value on each publish replaces them, pulling the images and reading the settings again; publish again after a setting changes. Without it, the deploy service sends `unspecified`, and a publish that changes nothing else in the pods leaves them running as they were.

2. **Check the release** from the deploy shell:

   ```sh
   cd $application
   IMAGE_TAG="local" docker compose run --rm deploy shell /infrastructure dev
   kubectl get pods --namespace $application-dev
   ```

### Accessing Services

To inspect or edit `/working` from your machine, mount the release's working folder on the `releases` efs volume over nfs, as a client of efs itself rather than a copy. The `workingspace` pod's `proxy` container wraps nfs in tls to the volume's mount target, presenting a certificate that names its access point, as the efs mount helper does, and listens on the pod's localhost only, so the way in is `kubectl port-forward`.

1. **Forward the nfs port** from the deploy shell, opened with the `deploy` service's port 2049 published to your machine:

   ```sh
   cd $application
   IMAGE_TAG="local" docker compose run --rm --service-ports deploy shell /infrastructure dev
   kubectl port-forward --address 0.0.0.0 --namespace $application-dev deployment/workingspace 2049:2049
   ```

   `docker compose run` publishes the service's ports only with `--service-ports`, so other deploy commands leave 2049 free; a local nfs server already holding 2049 keeps the shell from starting. The port is published on `127.0.0.1` only, since anything reaching it mounts the volume without credentials. The forward holds the shell, and drops when a publish replaces the pod.

2. **Mount `/working`** in another terminal, with the nfs client from `nfs-common`, like `sudo apt install nfs-common` on debian and ubuntu, wsl included:

   ```sh
   mkdir -p ~/working
   sudo mount -t nfs4 -o nfsvers=4.1,port=2049,rsize=1048576,wsize=1048576,hard,timeo=600,retrans=2,noresvport,cto,actimeo=1,lookupcache=positive 127.0.0.1:/dev/working ~/working
   # when done
   sudo umount ~/working
   ```

   The options are the efs mount helper's, with quick, strict close-to-open: a file's writes reach the volume when it's closed and show on its next open in the pods, which mount with the same options, and attributes and listings refresh within a second either way. `/dev/working` is the release's working folder, `dev` being its `NAMESPACE`, which its services see as `/working`; `127.0.0.1:/` mounts every release's directory in the stage. The agent's home is in it, as `agent`, and unlike in shell it can be changed from here, so take care with it while the orchestrator runs. Every file reads and writes as uid and gid 1000, the access point's user, whatever local user acts on it. On wsl, mount into the linux file system, like `~/working`, not under `/mnt/c`. Unmount before a publish replaces the pod: a mount whose forward is gone hangs until the forward is back, or until `sudo umount -l ~/working` detaches it. If the mount fails or hangs, `kubectl logs --namespace $application-dev deployment/workingspace --container proxy`, run in a second deploy shell opened as under Accessing Infrastructure, shows why, like a tls error from efs.

## Teardown

1. **Save anything worth keeping from `/working`**, if you want it, by mounting it as under Accessing Services and copying it to your machine. Skip this step when nothing there matters. Otherwise do it now: unpublishing removes the way in, and destroying the $application infrastructure deletes the `releases` volume with every file on it. The agent's sessions are there too, in `agent`.

2. **Unpublish every release**

   ```sh
   cd $application
   NAMESPACE="dev" IMAGE_TAG="local" docker compose run --rm deploy unpublish /infrastructure dev $project $application services
   ```

   Unpublishing leaves the release's files on the `releases` volume, the agent's home included, since its persistent volume retains them, for the next release with the same `NAMESPACE` to find; destroying the $application infrastructure deletes them.
