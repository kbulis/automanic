# automanic
Building and crafting supplies for autonomous agents.

Run a coding agent that you direct from chat, with its tools as small services beside it and a library of patterns for it to build from.

- [apparatus](apparatus/docker-compose.yaml) runs it all on your machine with docker compose. Start here, with [Try It Out](#try-it-out).
- [harness/services](harness/services) holds the services, each published as an image on docker hub:
  - [orchestrator/claudecode](harness/services/orchestrator/claudecode) runs claude code headless, with the tools the other services register. [orchestrator/claudeapi](harness/services/orchestrator/claudeapi) is an alternative that uses the anthropic api.
  - [feedback/discord](harness/services/feedback/discord) carries messages between you and the agent.
  - [shell/bash](harness/services/shell/bash) runs the agent's commands in a shared working folder.
  - [analyze/graph](harness/services/analyze/graph) maps the code in that folder, so the agent can find its way around.
  - [library/patterns](harness/services/library/patterns) unpacks the pattern library into that folder.
- The [pattern library](harness/services/library/patterns/automanic/instructions.md) holds reusable starting points, like a mono repo, terraform for aws and applications on eks, that the agent composes into a repo from your spec.

More coming soon...

## Try It Out

Start claude code in docker on your machine and talk to it in a discord channel. You'll need:

- Docker with compose. The images are built for amd64, so on arm, like apple silicon, run `export DOCKER_DEFAULT_PLATFORM=linux/amd64` first.
- A paid claude plan, and [claude code](https://code.claude.com/docs) installed to create a token.
- A discord server you can add a bot to.

1. **Create a discord bot.** In the [developer portal](https://discord.com/developers/applications), create an application, then:

   - On its **Bot** page, turn on **Message Content Intent**, and reset the token to get a new one to copy.
   - On its **Installation** page, under **Guild Install**, add the `bot` scope with the View Channels, Send Messages, Read Message History and Add Reactions permissions. Open the install link to add the bot to your server.

   Pick a channel for it, ideally a private one with the bot added, since anyone who can post there directs the agent. To copy the channel's id, turn on developer mode in discord's settings, then right-click the channel.

2. **Create a claude token.** It's printed once and lasts a year:

   ```bash
   claude setup-token
   ```

3. **Set up the apparatus.**

   ```bash
   git clone https://github.com/kbulis/automanic.git
   cd automanic/apparatus
   cp .env.example .env
   mkdir -p working
   ```

   Then set these in `.env`, which git ignores. Leave the rest as they are:

   | Variable | Value |
   |---|---|
   | `CLAUDE_CODE_OAUTH_TOKEN` | The claude token |
   | `DISCORD_BOT_KEY` | The bot's token |
   | `DISCORD_CHANNEL` | The channel's id |
   | `POSTING_AS_NAME` | The name the agent posts under |
   | `CLAUDE_MODEL` | The model to use, or empty for the orchestrator's default |

4. **Start it.**

   ```bash
   docker compose up --detach
   ```

   The bot posts that it's logged in and ready; give the tools a few more seconds to register. If it stays quiet, look in `docker compose logs orchestrator feedback`.

5. **Say hello.** Post in the channel, no mention needed. Your message gets a 🕶️ while the agent works, and the answer comes in one go, along with the tool calls it took. Some things to try:

   - *What tools do you have, and are they all up?*
   - *Write a python script in /working/leap that prints the next ten leap years, with tests, and run them.*
   - *Read /working/automanic/instructions.md and suggest patterns for a web application on eks.*

   The agent's `/working` is `apparatus/working` on your machine, so what it makes is there for you to open.

`docker compose down` stops it and leaves your files in `working`.

### Good to Know

- Every post in the channel, reply or not, continues one conversation. Restarting the services starts a new one.
- Create `working` yourself, as above, and again if you delete it. On linux, wsl included, docker would create it as root, and the services, which run as uid 1000, couldn't write to it. That's usually your own user's id (check with `id -u`); with another one, you and the services can't edit each other's files.
- `working/automanic` is replaced with a fresh copy of the pattern library on each start, so keep your own changes elsewhere.
- The services listen on ports 7000 to 7003, on `127.0.0.1` only. Keep them there: they don't authenticate requests, and the shell runs whatever it's sent.
