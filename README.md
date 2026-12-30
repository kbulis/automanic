# automanic
Building and crafting supplies for autonomous agents.

Try ./apparatus/docker-compose.yaml to take it for a spin...

```bash
cd apparatus
cp .env.example .env
mkdir -p working
docker compose up
```

Before `docker compose up`, set `CLAUDE_CODE_OAUTH_TOKEN`, `DISCORD_BOT_KEY`, `DISCORD_CHANNEL` and `POSTING_AS_NAME` in `.env`.

The services share the `working` folder with you, where the agent does its work. Create it yourself, as above, and again if you delete it: on linux, wsl included, docker would create it as root, and the services, which run as uid 1000, couldn't write to it. That's usually your own user's id (check with `id -u`); with another one, you and the services can't edit each other's files.

The agent's sessions stay in the orchestrator's container: they last through `docker compose restart`, and start over after `docker compose down` or when the container is replaced, as by a new image.

More to come.
