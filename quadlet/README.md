# Podman under systemd with quadlets

`labclock.container` is a quadlet: a systemd-style unit that describes a
container. podman generates the real unit file from it — no handwritten
`ExecStart=/usr/bin/podman run ...` boilerplate, no drift between the service
definition and the container definition.

Install on a fleet machine:

    mkdir -p ~/.config/containers/systemd
    cp labclock.container ~/.config/containers/systemd/
    systemctl --user daemon-reload
    systemctl --user start labclock
    sudo loginctl enable-linger labadmin   # survives logout and boot

What you get that `podman run` alone does not:

- restart policy enforced by systemd (verified here: kill the container,
  systemd brings it back)
- boot ordering and dependencies (`After=`, `Wants=`) in the language every
  other service already uses
- `loginctl enable-linger` makes a user service survive reboots, which is the
  difference between a demo and a service
- the container shows up in the same toolbox as everything else:
  `systemctl status`, `journalctl -u`

Observed on web1: the unit file shows `generated` in systemctl output, the
container runs as `systemd-labclock`, and a killed container was restarted by
systemd within seconds.
