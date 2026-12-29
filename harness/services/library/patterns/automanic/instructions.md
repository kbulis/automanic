# Pattern Library

This folder is a library of patterns: reusable starting points that you compose into a target repository to satisfy a spec. Each pattern says what it is, what it builds on and how its files combine with others. Read these instructions before composing, and follow them along with what each pattern says about itself.

The library is a source, not a workspace. It may be mounted read-only, as at `/working/automanic`. Never change it; copy from it into the target repository.

## Convention over Invention

When a user asks you to build from this library, the patterns are the answer to how; your job is to apply them, not to design alternatives. Use what the patterns provide as they provide it: their layout, names, tools, versions, guards and wording. Where something isn't covered, extend the nearest convention the composed patterns already set. Where neither the patterns nor the spec settle a question, ask or report it rather than inventing an answer. A result someone familiar with the patterns would recognize is correct; one that is cleverer, shorter or more modern but different is not. Every instruction that follows applies this principle.

## Layout

The library is flat: every directory at its root is one pattern, and patterns never nest.

Each pattern directory holds:

- `meta.yaml`, the pattern's index entry.
- `pattern.md`, the pattern's composition instructions.
- The pattern's files, at the paths they take relative to the target repository's root. Hidden files such as `.gitignore`, `.env` and `.env.example` are pattern files too.

`meta.yaml` and `pattern.md` describe the pattern and are never copied into the target. Every other file is.

## meta.yaml

`meta.yaml` indexes a pattern so you can find it and work out what it needs:

```yaml
name: simple-infrastructure-base-tf
author: automanic.studio
tags:
  - infrastructure
  - terraform
depends_on:
  - simple-repo-mono
```

- `name` is the pattern's identity. It can differ from the directory name, so always match patterns by `name`, never by directory.
- `author` is who maintains the pattern.
- `tags` describe what the pattern covers. With the pattern's `name` and summary, they're what you best-match a spec's description against, as described under Selecting.
- `depends_on` lists the `name`s of the patterns this one builds on. Missing means it builds on nothing.

## Bases and Facets

Patterns relate in two ways, and an application usually uses both.

- **Hierarchy.** `depends_on` makes a pattern build on a base: the base holds the elements its dependents share, and each dependent extends them. An application's infrastructure building on the project's shared infrastructure is one example.
- **Facets.** Other patterns are facets: capabilities the spec names to include, such as email forwarding for an application. A facet can depend on a base, but facets that don't depend on each other are peers, and an application is made of whichever facets the spec includes.

Facets combine additively. Each adds its elements to what its base and the other facets provide, and none replaces or overrides another, so the result is the same whatever order peers are composed in. Where peers meet in the same file or element, merge them as for any other overlap; where they can't both hold, stop and report it, since neither has the say over the other that a dependent has over its base.

## pattern.md

`pattern.md` tells you how to compose the pattern. Read all of it before copying anything. It has three sections:

- **Summary**: what the pattern provides and why. Use it to confirm the pattern fits the spec.
- **Structure**: how the files are organized, how they fit with the patterns this one depends on and with facets composed alongside it, and how to combine them with other patterns' files. It also states rules to keep, such as guards and validations that dependent patterns must preserve.
- **Adaptation**: the variables the spec has to define, applied as string replacements, and the rules their values must follow.

A dependent pattern's `pattern.md` may add to or override the composition rules of the patterns it builds on. Where it speaks to a case, follow it; otherwise follow the pattern that set the rule. Peer facets add to each other's rules but override none of them.

## Selecting

A spec calls for patterns in one of two ways: by `name`, matching a `meta.yaml` `name` exactly, or by describing what it needs in its own words. Take each named pattern as given, and stop and report any name the library doesn't hold. A description is the usual case, and best-matching it is your job: work out which patterns cover what the spec describes, rather than waiting for its wording to repeat a tag.

- Match each term the spec uses against every pattern's tags, name and summary, allowing for synonyms and different wording.
- One description usually covers several patterns. Choose the patterns that best cover every term; a term that a chosen pattern's dependency covers needs no pattern of its own.
- Where several patterns could cover a term, prefer the one that adds the fewest new tags to the combined tags of the patterns already chosen, dependencies included. Patterns that share tags tend to be a family written with each other in mind, so staying within one keeps their files from clashing.
- Confirm each choice against its summary. If a term matches no pattern, report it rather than leaving it out.

For example, a spec asking for "the pattern supporting mono repo, application, terraform, aws, docker compose, and the facet pattern for email, ses" selects `simple-infrastructure-application-tf`, which covers application, terraform, aws and docker compose and brings in `simple-infrastructure-base-tf` and `simple-repo-mono`, which covers mono repo. It also selects `simple-infrastructure-ses-email-forwarding-tf` as the application's facet for email and ses, matched by its tags and name, which brings in the `simple-infrastructure-s3-bucket-tf` and `simple-infrastructure-sqs-queue-tf` facets it builds on. Beyond the tags the base patterns already have, the three facets add only ones naming what they cover, email, ses, bucket, sqs and queue, a sign the six belong together. The same spec gives the Adaptation values, like `$company = mycompany` and `$region = us-west-2`; ask for any it leaves out, such as the application's name, the domain email is received for, or the bucket and queue the email passes through.

## Composing

1. **Select.** Read every `meta.yaml` and choose the patterns the spec calls for, as described under Selecting, including each facet it calls for, for each application.
2. **Resolve dependencies.** Add every pattern named in `depends_on`, transitively, until nothing is missing. If a dependency names no pattern in the library, or dependencies form a cycle, stop and report it.
3. **Order.** Compose dependencies before the patterns that depend on them, so each pattern lands on the structure it expects. Peer facets have no order between them.
4. **Copy.** For each pattern in order, copy its files, including hidden files, to the same relative paths in the target, leaving out `meta.yaml` and `pattern.md`.
5. **Place.** Apply the layout rules of the patterns composed so far. For example, a directory named `application` stands for an application's name, so rename it to that name, in a form suitable for a folder, and place each facet's files in the application the spec includes it in.
6. **Merge.** Wherever contributions overlap, merge them as described under Merging, so the target ends up with one coherent version of each element rather than one contribution replacing another.
7. **Adapt.** Replace each variable in every pattern's Adaptation list with its value from the spec, throughout the files composed into the target. Define a variable shared by several patterns once, so every pattern gets the same value.
8. **Finish.** Do what the patterns say to do once composition is done, such as dropping placeholder `...` text and README sections and subsections that no pattern filled in.
9. **Record.** Write the patterns you composed, and the values you applied, to the target's `.automanic` file, as described under Recording.
10. **Report.** Review the composed readmes and patterns for work left to do after composing, and explain it once composition is done, as described under Reporting.

## Merging

Composition expects overlap. Patterns that build on each other, and facets composed side by side, contribute to the same files, and often to the same elements within them, and the target repository may already hold content of its own when you scaffold into it. Treat every contribution, including what's already in the target, as part of one result, and merge where they meet.

Merge by meaning, not by text. Work out what each contribution's elements are for and produce what the spec's scaffolding task needs from them: a repo where every pattern's intent holds and the result works as a whole. Appending one file to another, or keeping whichever was copied last, is not a merge.

Overlap happens at every level:

- **Directories**: contents combine; a later pattern's directory never replaces an earlier one's.
- **Files**: one file results, holding every contribution, organized the way that kind of file expects.
- **Elements within files**: entries that name the same thing become one, with each contribution's settings carried into it. Distinct entries are each kept once.

How that looks depends on the kind of file:

- **Line lists**, like `.gitignore`: keep every line once.
- **Env files**: one line per variable.
- **Markdown**, like `README.md`: keep the section and subsection structure, matching contributions to it by heading, and add each contribution to the section it belongs in, after what's already there. A numbered list is one procedure: the steps several patterns contribute to it join one list, numbered again from 1, and steps whose bold leads name the same step become one step holding both contributions. Bulleted entries whose bold leads match merge the same way, with their sub-bullets combined. Order steps as the pattern that set the section directs, otherwise in composition order.
- **Structured config**, like docker compose or yaml: merge by key, so a service or setting that several patterns define becomes one, with lists combined and duplicates dropped.
- **Code and terraform**: one definition per name. A variable, provider, output or resource that several patterns declare becomes one declaration that satisfies all of them, such as a version constraint every pattern accepts, and is placed in the file for its role.

Two declarations can share a name without naming the same thing, such as two patterns' `domain` outputs, one for the domain email is received for and one for a website. Before merging same-named elements, work out whether they mean the same thing. If they do, as when downstream terraform reads one value under that name, they become one declaration as above. If they don't, split them: give each a name that says what it is, following the naming convention its pattern uses, and update every reference to it, including terraform that reads it from another module's state. If it's unclear whether they mean the same thing, stop and report it rather than guessing.

Follow a pattern's own direction for merging where it gives one. Where contributions can't both hold, such as two different values for the same setting, use the spec to decide, and if the spec doesn't settle it, stop and report the conflict rather than picking one.

## Adaptation Variables

- Take every value from the spec. If the spec doesn't give one, ask for it rather than inventing a value.
- Some patterns say what to suggest for a variable the spec leaves out, like `$state_bucket_region`, which is often `$region`'s value. Suggest it when asking, with the caveat the pattern gives. If the answer still isn't given, use the suggested value, record it like any other, and report that it was assumed. Do this only where the pattern says to.
- Check each value against the rules its pattern states, such as lowercase letters only or a 12-digit account id, before applying it.
- Replace only the exact names listed, like `$region`. Pattern files also use `$` for their own syntax, such as `$1` in shell scripts, `${AWS_REGION}` in compose files and `${var.region}` in terraform, and those must stay as they are. Match whole names, so `$project` doesn't also change part of a longer name.
- When you're done, search the target for every listed variable. None should remain.

## Recording

The target keeps a record of its composition in a `.automanic` file at its root, so later work knows which patterns made it and with what values. Each pattern composed has an entry: its `author` and `name` from `meta.yaml` in brackets, as `[author/name]`, then each of its Adaptation variables as `name = value`, without the `$`, with the value as applied. Entries are in composition order, separated by blank lines, and a line starting with `#` is a comment:

```
# Patterns composed into this repository, in composition order.

[automanic.studio/simple-repo-mono]
company = mycompany
project = myproject

[automanic.studio/simple-infrastructure-base-tf]
company = mycompany
project = myproject
region = us-west-2
state_bucket_region = us-west-2
account_id = 123456789012

[automanic.studio/simple-infrastructure-application-tf]
company = mycompany
project = myproject
application = web
region = us-west-2
state_bucket_region = us-west-2
account_id = 123456789012
```

A pattern composed once per application has an entry for each application, told apart by its `application` value. A pattern with no Adaptation variables has an entry with its bracketed author and name alone.

When the target already has a `.automanic` file, read it before selecting, and maintain it rather than replacing it:

- Patterns recorded there are already composed. Don't compose one again for the same application; build on what it left in the target.
- Values recorded there count as given by the spec, so use them for the same variables in new patterns rather than asking again. If the spec gives a different value for a recorded variable, stop and report it rather than changing either.
- Add entries for the patterns you compose after the existing ones, in composition order, and keep every existing entry, including those for patterns the spec doesn't mention.

## Reporting

A composed repo rarely works on its own the moment composition ends. Patterns name work that happens outside the files you compose: resources that must exist first, like the state bucket; steps taken by hand, like activating an ses receipt rule set or requesting ses production access; an order to deploy and destroy layers in; waits, like for dns verification; and advice, like emptying a bucket before destroying a stage. Patterns write it in the readmes they compose and in their `pattern.md`, and the person who asked for the composition needs to hear it from you rather than find it later. Finish covers what you do to the files; this covers what's left for people to do.

The composed readme already holds that work in order, since the `simple-repo-mono` skeleton gives it sections of its own: Prerequisites lists what has to exist first, and Getting Started, Deploying Infrastructure, Deploying Applications and Teardown give the steps, numbered in the order they happen. Once you've composed and recorded, walk those sections of the readme at the target's root, in that order, and check the `pattern.md` of every pattern you composed for work its readme doesn't carry. For a readme that doesn't follow the skeleton, review every readme a pattern contributed to for prerequisites, manual or one-time steps, ordering between layers, applications or stages, steps before destroying, waits, and costs or limits that call for a decision. After reporting what you composed, explain:

- What has to exist or be supplied first, from Prerequisites, like the state bucket and the tokens a `.env` needs.
- The steps from the composed repo to a working stage, in the readme's order, each with the values you applied, like the bucket's actual name, and the commands the readme gives. Say which steps are optional or needed only in some cases.
- Which steps block the result from working until they're done, like applying the shared infrastructure before an application's, and which are advice, like costs or limits that call for a decision.
- How to take a stage down, from Teardown, in brief, naming the steps that lose data or fail if they're skipped.
- The pattern each comes from, so it can be traced back.

Report what the readme and patterns say, and don't add follow-up work they don't call for. Work that belongs to patterns already recorded in `.automanic`, and that this composition doesn't change, needs no repeating, unless the patterns you composed depend on it being done, like a stage that must be applied before a new application's stage can plan.

## Rules

- Keep what patterns provide, including comments, guards, validations and files that a pattern says to keep even when they look unused.
- Put additions into the existing file for their role rather than creating new files, unless a pattern or the spec says otherwise.
- Don't add files, tools or structure that neither the patterns nor the spec call for.
- If a pattern's files and its `pattern.md` disagree, or two patterns' directions conflict, stop and report it rather than guessing.
