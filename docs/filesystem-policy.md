# Mewl Linux filesystem policy

## Scope

The `filesystem` RPM establishes stable directory names, directory modes,
root ownership, and the small set of compatibility symlinks needed by the
base operating system. It does not create accounts, populate runtime
filesystems, configure services, or own application data.

## Hierarchy and usr-merge

Mewl uses a deliberate usr-merged hierarchy:

- `/bin -> usr/bin`
- `/sbin -> usr/sbin`
- `/lib -> usr/lib`
- On RPM architectures whose standard `%{_lib}` is `lib64`,
  `/lib64 -> usr/lib64`
- `/var/run -> ../run`
- `/var/lock -> ../run/lock`

The links are relative, point into the same filesystem hierarchy, and must
not be replaced by real directories or reciprocal links.

On x86_64, the RPM platform's standard `%{_libdir}` is `/usr/lib64`.
That is the architecture-specific 64-bit library directory. `/usr/lib`
remains a distinct directory; it is not a symlink to `/usr/lib64`, nor is
`/usr/lib64` a symlink to `/usr/lib`. Other architectures use their
standard RPM `%{_lib}` and `%{_libdir}` values. The spec must not redefine
standard RPM directory macros.

## Directories created by this package

| Directory | Purpose |
|---|---|
| `/boot` | Mount point / destination for boot-related files in a full installation |
| `/dev`, `/proc`, `/sys` | Runtime-managed device and kernel interface mount points |
| `/etc` | System-wide configuration root; `/etc/opt` is for optional software configuration |
| `/home`, `/root` | User home hierarchy and root's home |
| `/media`, `/mnt` | Removable-media and temporary mount points |
| `/opt` | Optional application software |
| `/run`, `/run/lock` | Volatile runtime state and lock directory |
| `/srv` | Data served by this system |
| `/tmp` | Temporary files |
| `/usr` | Read-only shareable operating-system software hierarchy |
| `/usr/bin`, `/usr/sbin` | User and administrative commands |
| `/usr/include` | Development headers |
| `/usr/lib`, `/usr/lib64` | Library hierarchy; x86_64 uses the latter for 64-bit libraries |
| `/usr/libexec` | Private executable helpers |
| `/usr/share` | Architecture-independent data, documentation, locales, manuals, terminfo and zoneinfo |
| `/usr/src` | Source trees |
| `/usr/local` | Locally administered software and its standard subdirectories |
| `/var/cache` | Re-creatable cached data |
| `/var/lib` | Persistent variable state |
| `/var/local` | Local variable data |
| `/var/log` | Log-file hierarchy |
| `/var/opt` | Variable data for optional software |
| `/var/spool` | Queued/spooled work |
| `/var/tmp` | Temporary files retained across reboots |

The package creates only the listed directory roots and standard shared-data
subdirectories. Service-specific directories (for example, an nscd cache),
log files, mail spools, package databases, and application state are owned by
the packages that use them.

## Ownership and permissions

All directories and symlinks in this package are owned by `root:root`.
Account-dependent ownership must be established by the package that creates
the account and the service-specific directory; this package must not invent
system users or groups.

| Path | Mode | Rationale |
|---|---:|---|
| Ordinary hierarchy directories | `0755` | Existing policy; readable/traversable, writable only by root |
| `/root` | `0750` | Preserves the existing restricted root-home policy |
| `/tmp`, `/var/tmp` | `1777` | Shared writable temporary areas; sticky bit prevents users deleting each other's entries |
| `/run`, `/run/lock` | `0755` | Root-owned volatile runtime hierarchy; packages/services set narrower permissions on their own entries |
| `/var/log`, `/var/cache`, `/var/lib`, `/var/spool` | `0755` | Root-owned parent directories; service-specific children define tighter access as needed |

No legacy log files (`btmp`, `lastlog`, `wtmp`) are created here.
Their formats, ownership and lifecycle belong to the logging/accounting
components that choose to provide them.

## Runtime-managed mount points

`/dev`, `/proc`, `/sys`, and `/run` are created empty. The RPM must not
copy host device nodes, process data, kernel state, sockets, or runtime files
into its buildroot. A container runtime or the running operating system
populates or mounts these locations. `/run/lock` is the sole static child
created under `/run`.

## /var conventions

`/var/run` and `/var/lock` are compatibility symlinks, not independent
directories. Persistent state belongs under `/var/lib`; re-creatable cache
belongs under `/var/cache`; logs under `/var/log`; queues under
`/var/spool`; temporary data under `/var/tmp`. Packages own their own
service-specific descendants.

## Package boundaries

This RPM does not own `/etc/passwd`, `/etc/group`, shell startup files,
proxy settings, readline configuration, clock/console configuration,
modprobe rules, `/etc/fstab`, `/etc/mtab`, or log data files. It has no
runtime package dependencies and does not require systemd, a bootloader,
a kernel package, or hardware-specific software.

## Initial container account minimum

Account management is intentionally external to this package. At minimum,
the initial container's account database needs:

- `root`: UID 0, primary GID 0, home `/root`, and a valid shell if login
  shells are used.
- `root` group: GID 0.

An unprivileged `nobody`/ `nogroup` identity (commonly UID/GID 65534) is
optional and should be added only if a workload or package needs it. Add
service accounts and groups only alongside the services that require them.
