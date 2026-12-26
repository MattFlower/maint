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
