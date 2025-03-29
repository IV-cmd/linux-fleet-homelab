# Ansible vs Puppet — same fleet, both tools, honest comparison

Both are live in this lab: Ansible configures the whole fleet, and Puppet
manages `web1` and `node3` with `puppet/fleet.pp` (a package, a user, the
motd, a service — deliberately overlapping with Ansible territory so the
difference is visible).

## The real difference is the model, not the syntax

- **Ansible is a push.** You run it, it ssh'es in, does its work, leaves.
  Between runs, it knows nothing about the machines. Configuration drift only
  gets fixed the next time you choose to run it.
- **Puppet is a pull (in its real deployment).** An agent on every machine
  wakes up every 30 minutes, fetches its catalog, and *reverts your manual
  edits*. The machine is continuously forced back to the declared state
  whether or not anyone is watching.

The motd in the lab manifest says "hands off, edits will be reverted" —
with a puppet agent on a timer, that sentence is literally true. With
Ansible, an edit survives until the next manual run.

## What using both on the same machines taught

- **Ordering.** Puppet resources have no inherent order — the catalog builds
  a dependency graph, and you declare edges (`require`, `before`) only where
  they exist. Ansible tasks run top to bottom, always. Ansible is easier to
  read, Puppet is easier to parallelize and harder to accidentally rely on
  order you didn't declare.
- **State.** Ansible's idempotence comes from each module checking reality at
  run time. Puppet's comes from the same place — but the agent's schedule
  means the check happens constantly instead of when remembered.
- **The overlap conflict is real.** Running both on overlapping resources
  (same motd, same user) means the two tools fight. In the lab the motd is
  Puppet's and everything else is Ansible's — a tool needs to own a resource,
  full stop.
- **Standalone vs master.** This lab uses `puppet apply` with no master —
  fine for two machines, and it hides exactly the feature (continuous
  enforcement) that justifies Puppet at scale. At CERN scale, with thousands
  of machines you cannot ssh-loop over, the pull model is not a preference,
  it is the only shape that works.

## When I'd pick which

- Small fleet, humans in the loop, orchestrated multi-step operations
  (rolling patches!): Ansible.
- Large fleet, continuous compliance, machines you never want to think about
  individually: Puppet.
- The honest answer for most small labs: Ansible first, and reach for Puppet
  when "did anyone actually run the playbook this month" becomes the incident.
