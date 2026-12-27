# The Mac that maint runs on, and the address it opens at.

host := "prismatic"
url := "https://maint.mattflower.net"
image := "ghcr.io/mattflower/maint:latest"
export PATH := home_directory() / ".blood/bin" + ":" + env("PATH")

# List the commands
default:
    @just --list

# Run the tests that don't need the model
test:
    blood test --skip-tag model

# Push what is committed, wait for GitHub to build it, then install it where maint runs
deploy: test
    #!/usr/bin/env bash
    set -euo pipefail
    say() { printf '\n==> %s\n' "$*"; }
    die() { printf '\n%s\n' "$*" >&2; exit 1; }

    [ -z "$(git status --porcelain)" ] || { git status --short >&2; die "Commit these first. Only what is committed gets deployed."; }
    commit=$(git rev-parse HEAD)

    say "Pushing $(git log -1 --format='%h %s')"
    git push origin "$commit:refs/heads/main"

    say "Waiting for GitHub to test and build it, which takes about 4 minutes"
    run=""
    for _ in $(seq 1 30); do
      run=$(gh run list --workflow build.yml --branch main --commit "$commit" --limit 1 --json databaseId --jq '.[0].databaseId // empty')
      [ -z "$run" ] || break
      sleep 2
    done
    [ -n "$run" ] || die "GitHub hasn't started a build for this commit. Nothing was installed."
    gh run watch "$run" --exit-status --compact --interval 10 || die "The build didn't succeed, so nothing was installed. See: gh run view $run --log-failed"

    say "Installing it on {{ host }}"
    # Moved into place in one step, because {{ host }} runs this script every minute.
    scp -q deploy/maint-mini "{{ host }}:.maint/maint-mini.new"
    ssh "{{ host }}" 'export PATH="/opt/homebrew/bin:$PATH" && chmod 755 ~/.maint/maint-mini.new && mv ~/.maint/maint-mini.new ~/.maint/maint-mini && ~/.maint/maint-mini update'

    installed=$(ssh "{{ host }}" 'PATH="/opt/homebrew/bin:$PATH" container image inspect {{ image }}' | grep -m1 'image.revision' | grep -oE '[0-9a-f]{40}' || true)
    [ "$installed" = "$commit" ] || die "{{ host }} now has ${installed:-an unknown version}, not $commit. Was something else pushed in the meantime?"
    for _ in $(seq 1 15); do
      if curl -fsS -o /dev/null --max-time 5 "{{ url }}"; then say "$(git log -1 --format=%h) is running at {{ url }}"; exit 0; fi
      sleep 2
    done
    die "It is installed, but {{ url }} doesn't answer. See: ssh {{ host }} '~/.maint/maint-mini logs'"
