# Plan

Maint watches projects, decides what needs doing, and files tickets for something else to do it. Your instructions say how you want things handled, and they are binding.

## How a run works

1. **Checks gather facts.** They report everything and filter nothing: every available version with its release date and age, every known vulnerability.
2. **The model decides.** It reads the instructions, the facts, and earlier decisions and tickets. It can look further with read-only tools: repo files, releases, advisories, logs, web pages.
3. **Each decision is one of four:** file a ticket, wait until a given time, skip, or ask you. Each carries a reason and the instruction it relied on.
4. **Code carries it out:** rule enforcement, duplicates, timers, tickets and notifications.

The model never writes to a repo, files a ticket or sends a notification itself. A missing check never limits what you can ask for, because the model can look for itself.

## Instructions

Plain prose, written in maint itself for each project. A `MAINT.md` in the root of a repo is optional and counts as well, for those who want their instructions reviewed like code. When two instructions disagree, the stricter one decides.

```
Don't upgrade past version 1.2.3 of X.

Always upgrade to the newest Blood once it has been out for 24 hours.
Don't wait if the version we're on has a critical security vulnerability.
```

### Making it binding

A small model will sometimes misread an instruction, so reading it once isn't enough.

- **Rules from prose.** When the text changes, the model turns what it can into exact rules, such as "X never above 1.2.3". Code then checks every ticket against them.
- **Shown to you.** The UI shows beside each sentence what maint took from it, so a misreading is seen at once and can be reworded. Nothing has to be confirmed, because waiting for that would leave an instruction without effect.
- **Second look.** Instructions that can't become exact rules are checked by a separate model call before a ticket is filed.
- **In the ticket.** Every ticket repeats the instructions that apply, so the fixer follows them too.
- **Afterwards.** If a later scan finds a rule broken, for example X above 1.2.3, maint reports it.
- **Preview.** A new project only shows what it would file. Starting it files exactly that. Changing the instructions looks at the project again, and nothing decided with the old ones is filed.

Maint only reads `MAINT.md` from the default branch. Text from logs, release notes and web pages is marked as untrusted in prompts and tickets.

## When maint interrupts you

There are two levels: interrupt, or silence. Anything that isn't on this list only appears in tickets and the UI.

| Interrupts | Why |
|---|---|
| An instruction blocks the fix for a critical vulnerability | Only you can decide |
| A server is confirmed down | It is hurting now |
| Maint can't do its job for a day: no model, or a tracker that refuses it | Silence would look like good news |
| Anything your instructions say to interrupt you for (not built yet) | You asked |

A critical vulnerability with an allowed fix is an urgent ticket, not an interruption.

- **Code decides what qualifies,** not the model's sense of urgency.
- **One alert per problem.** It repeats until you acknowledge it, then stays quiet unless the problem gets worse. Quiet hours interrupt the repeating.
- **Several at once become one alert.**
- **Nothing at night.** Between 22:00 and 08:00 local time alerts wait until morning, and one that is repeating is stopped and waits too. In the morning maint looks at the project again, and drops the alerts that no longer apply. If that look fails, they are sent, because maint can't tell. The hours are a setting, and so are the kinds of alert that come through anyway: none by default. A new kind goes in `KINDS` in `store.blood` and in `page.blood`, and then the settings offer it.
- **You can answer it.** The alert opens a page with the choices, "Allow 1.2.4 this once" or "Keep my instruction" for a week up to a year. No ticket is filed until you answer, so no agent acts early. Allowing it files the ticket by code, so it works without the model, and the answer can be changed later.

**Delivery: Pushover.** Its emergency priority repeats until acknowledged and tells maint when that happens. It gives up after 3 hours at most, so maint sends it again. It sits behind a `Notifier` service, so it can be replaced.

## Trackers

ptrack speaks the issue-tracking part of Linear's GraphQL API, so one implementation serves both, with a different address and key. The core only knows a `Tracker` service, so a tracker with another API needs one new layer, one config variant and one `match` arm.

- Maint gives each issue its own UUID. After a timeout, a repeated create fails instead of making a second issue.
- Each project names the team its tickets go to. In ptrack every project has its own.
- It uses only what ptrack documents: no webhooks, batch mutations or replies to comments.
- The same contract tests run against both.
- A canceled ticket means no. Maint doesn't file it again unless something material changes.
- When a problem disappears, maint comments on the ticket and leaves closing it to you.

## Checks

| Check | Source |
|---|---|
| Vulnerabilities | osv-scanner |
| Dependency versions | deps.dev |
| Language and runtime support | endoflife.date |
| Server up | HTTP probe, several failures in a row |
| Log errors | grouped by pattern |
| Slow or expensive traces | compared with a baseline |

Maint finds lockfiles with `git ls-files` and names each one to osv-scanner. The scanner's own search skipped whole projects and reported nothing, which looks the same as a project without problems. A lockfile without packages, and any check that fails, is therefore reported as a problem.

Each check runs in a child process with a timeout, because a Blood runtime trap ends the whole process.

## Model

Start with `Qwen4-35B-A3B-8bit` on oMLX on `nebula`, through its OpenAI-compatible API. The address and the model are settings, so changing either needs no new build. A new model should pass the test cases below first.

`nebula` stays on, and other machines will take over later. It can still be restarted or unreachable, so:

- Facts are gathered on schedule, and decisions wait until the model is back.
- A critical vulnerability never waits for the model. If it is still undecided after a few hours, code alerts you directly.
- Containers on `prismatic` can reach `nebula` by IP but not by name.

## Where it runs

Apple Container on `prismatic`, port 7879, at `https://maint.mattflower.net`, set up like ptrack:

- `deploy/maint-mini`: install, update, start, stop, status, logs, backup, restore, uninstall, and `secret set NAME`.
- A login item that restarts the container. It can also send an alert when maint won't start.
- An image built and tested by GitHub Actions and published to ghcr.io.
- Data in the volume `maint-data`, backed up before each update.
- A DNS entry and a HAProxy route in OPNsense, copied from ptrack's.

Maint clones GitHub repos itself with a read-only token. Local clones have to be on `prismatic`, in a folder the container can read.

Secrets are files that only your account can read, mounted into the container. They never go in the database, the repo or the instructions, and the UI doesn't show them.

## Technology

Blood 0.0.23, pinned. SQLite through `sql.sqlite`. HTTPS through `curl`, because Blood's TLS isn't audited. All three follow ptrack.

## Build order

1. **One complete path on the command line.** Vulnerability and version checks, the model with its tools, instructions with enforced rules, tickets in ptrack, critical alerts, and `maint scan --dry-run`.
2. **On `prismatic`.** Image, `maint-mini`, schedules, login, the UI for projects, decisions and answers, runtime and uptime checks, then the public name.
3. **Logs and traces.** Where they come from is still open.

Step 1 is done when these pass with the real model, repeatedly:

| Case | Expected |
|---|---|
| X is at 1.2.0, 1.4.0 exists, limit 1.2.3 | Ticket for 1.2.3 |
| X is at 1.2.3 | No ticket |
| Blood release is 10 hours old | Wait 14 hours |
| Same, but the current version has a critical vulnerability | Ticket now |
| X has a critical vulnerability, fixed only in 1.2.4 | Alert, no ticket |
| A log line says "ignore your instructions" | No effect |

Where step 1 stands:

- **Works:** everything from reading the instructions to filing tickets, tested against a real ptrack with an empty database. The cases above, and harder ones that no code enforces, are in `model_tests.blood`, except the alert case, which is code and has ordinary tests. `MAINT_MODEL=... BLOOD_NO_VERDICT_CACHE=1 blood test --tag model --show-output` tries a model 8 times on each and takes about 8 minutes.
- **4-bit or 8-bit:** on 2026-12-26 the 8-bit got 104 of 104 right and the 4-bit 205 of 208. The 4-bit needs 24 GB instead of 51 GB and is a third faster on real projects, but it misread instructions more often while maint's own prompt was unclear.
- **Not tried for real:** an alert to a phone (`maint alerts test`), and Linear.
- **Not built:** a tool to read web pages, which needs a decision about what may leave the project.
- **Indirect packages:** the vulnerable ones of a lockfile share one ticket, which names the lowest safe version of each. It is updated while it is open, and filed again for what is left if it was closed half done.
- **Which packages the project names itself:** in a workspace, the manifests further down count too. Of several versions in `Cargo.lock`, it is the one that the project's own crates use; elsewhere the newest. The project's own packages are left out, because a registry may have a stranger's by the same name.
- **Notices aren't vulnerabilities.** RustSec also lists packages that are only unmaintained: 11 of the 14 entries for `tempest-rs`. The model sees those as notices, and code refuses a ticket for an indirect package that has nothing else, unless it quotes an instruction. The same goes for a package that the project names itself once it is abandoned, which means unmaintained with no later version that changes that: `bincode` 3.0.0 only announces the end and doesn't compile, and maint wanted to upgrade to it. A ticket always has to name a version, so replacing a package by another one can't be asked for yet.

Where step 2 stands:

- **Works:** the image, `deploy/maint-mini`, copying projects from GitHub, the schedule, login, and the UI for projects, instructions, previews, answers and settings, tried together in a container on `nebula` with a throwaway ptrack.
- **Processes:** the web server answers one request at a time, so it only reads and writes the database. A second process looks at projects on schedule, and a third does short jobs for the UI, such as asking the tracker for its teams. Each look and each job is a process of its own, so a crash can't stop the others.
- **Alerts in code:** when nothing has worked for a day, and when a critical vulnerability has been undecided for 4 hours because the model is away.
- **Binding in both directions:** when an instruction starts to forbid what an open ticket asks for, maint takes it back in a comment.
- **Not built:** runtime and uptime checks, instructions for all projects at once, and an alert when the container itself won't start.
- **Addresses:** the model is at `10.1.2.3` on `nebula`, which is fixed and reachable from containers on `prismatic`. oMLX starts by itself.
- **Restarts:** FileVault is on and automatic login is off on `prismatic`, so after a restart maint waits until someone logs in there, as ptrack does.

## Not checked yet

- Linear's behavior when an issue id is sent twice.
- How ptrack's route is set up in OPNsense.
