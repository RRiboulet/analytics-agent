---
name: devcontainer
description: Run project commands in a devcontainer or diagnose container startup, mounts and permissions.
---

Check for /.dockerenv and read the project devcontainer configuration. Inside the container, run commands directly in the documented directory. On the host, use `devcontainer exec --workspace-folder <repo> <command>` or `devc <name> -- <command>`. Start a missing container with `devcontainer up --workspace-folder <repo>`.

Check service health, user IDs and mounts before changing permissions. Keep published development ports on loopback. Preserve named volumes and check for running sessions before recreating a container. Use noninteractive commands for automated checks.
