# Crystal OS Distributed Edition (experimental)

This branch is an isolated development line. It does not replace or update the existing Crystal OS installation.

## Goals

Build a distributed Crystal OS generation with four additional roles:
- `turtle`: coordinator and deployment/build controller.
- `optimized-server`: lightweight server role and task scheduler.
- `optimized-client`: lightweight client role that can submit and receive tasks.
- `optimized-screen`: monitor-focused role for dashboards and distributed-work visualization.

The existing Mobile mode remains unchanged and is not part of this first migration.

## Compatibility and safety rules

1. Existing `main` branch and existing installations must remain untouched.
2. All new files live under `distributed/`; do not overwrite `/CrystalOS/` files from the legacy installer.
3. The turtle communicates with workers through a modem and Rednet.
4. A worker must explicitly opt in by running/approving the distributed agent. A turtle cannot silently install software on arbitrary computers that are not listening for an authorized deployment.
5. Never execute arbitrary Lua source received over the network. Distributed jobs use named, registered task handlers with validated arguments.
6. Workers advertise capabilities and load, accept bounded jobs, return results, and send heartbeats.
7. The scheduler must account for CC:Tweaked's cooperative event loop. Long-running handlers must yield periodically and support cancellation.
8. This is a separate distributed system, not a transparent shared-memory computer. Computers cannot pool their RAM into one address space.

## Proposed layout

- `distributed/README.md`: architecture and safety contract.
- `distributed/turtle.lua`: turtle-side coordinator entry point (planned).
- `distributed/worker.lua`: opt-in worker agent (planned).
- `distributed/protocol.lua`: message validation and protocol helpers (planned).
- `distributed/roles/server.lua`: optimized server role (planned).
- `distributed/roles/client.lua`: optimized client role (planned).
- `distributed/roles/screen.lua`: optimized Screen Mode role (planned).
- `distributed/tasks/`: built-in, bounded task handlers (planned).

## Deployment outline

1. Install/run the turtle controller on the designated turtle.
2. Enroll each worker explicitly with its computer ID and role.
3. Install the worker agent only on enrolled computers.
4. Register permitted task handlers and resource limits.
5. Start the optimized server scheduler.
6. Clients submit named jobs; the scheduler dispatches them to eligible workers.
7. Screen Mode displays worker health, queue depth, task progress, and notifications.

## Status

Architecture specification only. No existing Crystal OS files or installations have been changed. Runtime code and Minecraft validation are still pending.
