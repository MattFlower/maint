# Intro

Today, it is really easy to create apps with Claude. What happens the minute you're done with them
and they are simply running? Who:

- Identifies the errors that shows up in the logs?
- Identifies traces that seem unusually long or expensive?
- Identifies that the programming language needs an update?
- Identifies dependencies that need updates?
- Identifies that the server isn't running?
- Figures out there is a CVE that applies to your server that needs to be fixed now?

Those are the ideas that started maint. We'll do this and a lot more. Even better, we should be able to do it with open source models to keep maintenance inexpensive.

# What are we going to do with this information?

Maint is not meant to fix bugs. It is meant to find the issues so something else can fix them. Ideally this something else (your software factory thing?) will handle that part.

For today, we'll be putting this information into Linear.

# One Project or Many?

I write a lot of projects these days. It doesn't make sense for me to host a bunch of instances of maint. Instead, maint allows multiple projects to be managed. Those projects will have github repositories, local code clones, or both.

# Seeing what's going

Maint has a UI. The UI helps you to configure projects, see information about the checks that have been running, etc.

# What language?

Maint is written in [Blood](https://blood-lang.org). Why? Probably because languages don't really matter that much anymore.

# Tell it what you want

Put a `MAINT.md` in a project and write down how you want it maintained, in your own words:

```
Don't upgrade past version 1.2.3 of libfoo.

Always upgrade to the newest Blood once it has been out for 24 hours. Don't wait if the version
we're on has a critical security vulnerability.
```

What it says is binding. Code enforces the exact limits, whatever the model thinks. If an instruction stops a critical vulnerability from being fixed, maint sends an alert to your phone and leaves the decision to you. Without a `MAINT.md`, everything that is out of date gets a ticket.

A package that is only there because another one needs it gets no ticket for merely being old. Those with known vulnerabilities share one ticket for each lockfile.

# Run it on a Mac mini

This runs maint in [Apple Container](https://github.com/apple/container), using the image that GitHub builds from this repository. You need a Mac with Apple silicon, Apple Container (`brew install container`), and a model behind an OpenAI-compatible API, such as [oMLX](https://github.com/jundot/omlx). On the mini:

```sh
curl -fsSLO https://raw.githubusercontent.com/MattFlower/maint/main/deploy/maint-mini
bash maint-mini install --model-url http://10.0.0.5:8989/v1 --ptrack https://ptrack.example.com
```

Use the model's IP address, because containers don't know the names of computers on your network. Leave `--ptrack` out to file tickets in Linear. This starts maint and adds a login item that starts it again after a restart or a crash.

The script copies itself to `~/.maint/maint-mini`. Use that copy from then on, and give it the keys it asks for:

```sh
~/.maint/maint-mini secret set omlx
~/.maint/maint-mini secret set ptrack
~/.maint/maint-mini secret set pushover-token
~/.maint/maint-mini secret set pushover-user
~/.maint/maint-mini secret set github        # only for private repositories
~/.maint/maint-mini project add myapp --repo me/myapp --team APP
```

The key for ptrack needs the permissions "Read", "Create and update issues" and "Create comments". The one for GitHub needs read access to the contents of the repositories.

| Command | What it does |
|---|---|
| `project list`, `status` | show the projects, and how the last look at each went |
| `scan NAME --dry-run` | shows what maint would do, without doing it |
| `instructions NAME` | shows how maint understands a project's `MAINT.md` |
| `alerts test` | sends a test alert to your phone, even at night |
| `update` | backs up, then switches to the newest image |
| `start`, `stop`, `logs` | what they say |
| `backup [FILE]`, `restore FILE` | copy the database out, or put a copy back |
| `uninstall` | removes the container and the login item, and keeps the data and keys |

maint looks at every project every 6 hours, and sooner when something it was waiting for is due. If it can't do its job for a day, for example because the model is gone, it sends an alert. Alerts wait until morning between 22:00 and 8:00.

Settings are in `~/.maint/mini.conf`. Keys are files in `~/.maint/secrets` that only your account can read. To use another model, run `install --model NAME`.

# Work on it

You need [Blood](https://github.com/anomalyco/blood) 0.0.23, `osv-scanner` (`brew install osv-scanner`), git and curl.

```sh
blood test --skip-tag model
blood build maint.main -o bin/maint
bin/maint scan ~/code/myapp --dry-run
```

`model_tests.blood` holds the cases that a model has to get right every time. They need the real model and take about 5 minutes: `MAINT_MODEL=NAME BLOOD_NO_VERDICT_CACHE=1 blood test --tag model --show-output`.

Every push to `main` is tested, built and published as `ghcr.io/mattflower/maint:latest` for arm64. To build the image yourself, run `container build --cpus 6 --memory 8G -t maint:dev .`, because Apple's builder barely moves with its usual 2 GB, and then `deploy/maint-mini install --image maint:dev --model-url URL`.
