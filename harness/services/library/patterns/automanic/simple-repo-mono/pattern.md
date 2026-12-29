## Summary
Mono repo base layer to anchor infrastructure and application layers. Keeping a multi-application project in one repo means one commit hash pins every application, the contracts between them, their shared infrastructure and the tests that cover them, so a change that crosses applications lands, reviews and rolls back as a single change, and nothing has to coordinate versions across repos. Used as an empty placeholder that sets the constraints for how dependent patterns compose into the repo.

## Structure
The repo root holds what the whole project shares, and patterns whose contribution serves every application place their files there.

Each application gets its own directory at the root, and patterns place everything that belongs to only one application inside that application's directory. Patterns write this directory as `application`, a placeholder for the application's name in a form suitable for a folder; when composing, replace it with that name. A dependent pattern may narrow the naming further.

Files in this pattern are placeholders for composition. When patterns contribute to the same path, combine their contributions rather than letting one replace another, and follow a dependent pattern's own direction for how to combine where it gives one.

`README.md` is a skeleton of sections, some split into subsections, each holding `...` where contributions go. Dependent patterns write their part as the sections and subsections of this skeleton that fit, under the same headings, replacing the `...` and adding to what other patterns have already written there, and add a section only when none fits. Once composed, drop any `...` left behind and any section or subsection that no pattern filled in.

Each section has one job, so a reader finds each thing once, where they'd look for it:

- **Summary**: what the project is, in a few sentences.
- **Layout**: what lives where, as a list of paths and what each holds.
- **Prerequisites**: what has to exist or be obtained before starting, as a list. A token, id or credential names the variable it's configured as in parentheses after it, like a bot token (`BOT_KEY`), so the reader knows it goes in configuration.
- **Getting Started**: the steps that prepare a fresh clone: building tools, then setting up each `.env`, root first, then each application's, with the variables that level needs, then any setup an application needs to run locally.
- **Infrastructure**: Layers describes each layer of infrastructure and what it holds, then Deploying Infrastructure gives the steps to deploy a stage, layer by layer, global, shared, then each application; Commands says once what each deployment command does; and Accessing Infrastructure gives the steps to reach and inspect what's deployed.
- **Applications**: what each application is for and what it's made of.
- **Deployment**: Deploying Applications gives the steps to deploy each application onto its deployed infrastructure, one numbered list per application, introduced by its name, and Accessing Services the steps to reach deployed services from your machine, like a port forward.
- **Development** and **Testing**: working on and testing the applications.
- **Teardown**: the steps to take a stage down, in reverse of how it was built: each application's releases, then each application's infrastructure, then the shared infrastructure, then the global.

Write procedures as numbered steps. Each step leads with its action in bold, like **Build the deploy image**, then gives its commands, then says why it's needed and what to watch for. The bold lead names the step: a pattern that adds to a step another pattern wrote, like an application facet adding its variables to the application's `.env` step, repeats that step's lead, and the two merge into one step. Layers works the same way, as one bullet per layer led by its name in bold, like **Shared** or the application's name, and a pattern that adds to a layer repeats its lead with its own parts as sub-bullets. Building procedures run in composition order, each pattern's steps after those of the patterns it builds on. Teardown runs the other way, each pattern's steps before those of the patterns it builds on, and a warning that belongs to a step, like copying files out before a volume is destroyed, joins that step rather than standing alone. Show each command once, in the step that runs it, and refer to that step by its section's name rather than repeating it. Don't refer to "above" or "below", since where text lands depends on what else is composed.

## Adaptation
The following variables should be defined by spec and applied as string replacements:  
$company
$project

Dependent patterns use the same values, so define each once in the spec for every pattern composed into the repo.
