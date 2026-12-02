Summary:        Minimal Mewl Linux filesystem hierarchy
Name:           filesystem
Version:        1
Release:        1%{PKG_RELEASE}
License:        GPLv3
Vendor:         Mewl Linux
Distribution:   Mewl Linux
URL:            https://github.com/elaverick/filesystemBuild

%description
Provides the base directory hierarchy and compatibility symlinks for Mewl
Linux. This package owns only filesystem structure; it does not manage
accounts, runtime state, mounts, services, or general system configuration.

%prep

%build

%install
# Root-level filesystem and runtime mount points.
install -d -m 0755 \
    %{buildroot}/boot \
    %{buildroot}/dev \
    %{buildroot}/etc \
    %{buildroot}/etc/opt \
    %{buildroot}/home \
    %{buildroot}/media \
    %{buildroot}/mnt \
    %{buildroot}/opt \
    %{buildroot}/proc \
    %{buildroot}/run \
    %{buildroot}/srv \
    %{buildroot}/sys \
    %{buildroot}/var

# Preserve the existing private root-home permission.
install -d -m 0750 %{buildroot}/root

# Shared temporary directories must be writable by all users.
install -d -m 1777 \
    %{buildroot}/tmp \
    %{buildroot}/var/tmp

# Runtime lock directory; /var/lock is a compatibility link.
install -d -m 0755 %{buildroot}/run/lock

# Standard RPM macros select the architecture-specific library directory.
# On x86_64, _libdir is /usr/lib64; /usr/lib remains a distinct directory.
install -d -m 0755 \
    %{buildroot}%{_bindir} \
    %{buildroot}%{_includedir} \
    %{buildroot}/usr/lib \
    %{buildroot}%{_libdir} \
    %{buildroot}%{_libexecdir} \
    %{buildroot}%{_sbindir} \
    %{buildroot}%{_datadir} \
    %{buildroot}%{_usrsrc}

# Locally administered software hierarchy.
install -d -m 0755 \
    %{buildroot}/usr/local/bin \
    %{buildroot}/usr/local/etc \
    %{buildroot}/usr/local/games \
    %{buildroot}/usr/local/include \
    %{buildroot}/usr/local/lib \
    %{buildroot}/usr/local/man \
    %{buildroot}/usr/local/sbin \
    %{buildroot}/usr/local/share \
    %{buildroot}/usr/local/src

# Shared architecture-independent data.
install -d -m 0755 \
    %{buildroot}%{_datadir}/doc \
    %{buildroot}%{_datadir}/info \
    %{buildroot}%{_datadir}/locale \
    %{buildroot}%{_datadir}/man \
    %{buildroot}%{_datadir}/misc \
    %{buildroot}%{_datadir}/terminfo \
    %{buildroot}%{_datadir}/zoneinfo

for section in 1 2 3 4 5 6 7 8; do
    install -d -m 0755 "%{buildroot}%{_datadir}/man/man${section}"
done

# Variable data roots. Service-specific subdirectories belong to their
# respective packages, which can establish their required ownership.
install -d -m 0755 \
    %{buildroot}/var/cache \
    %{buildroot}/var/lib \
    %{buildroot}/var/local \
    %{buildroot}/var/log \
    %{buildroot}/var/opt \
    %{buildroot}/var/spool

# usr-merge links. _lib controls whether this architecture has a separate
# lib64 entry point; no architecture path is hardcoded in RPM macros.
ln -s usr/bin %{buildroot}/bin
ln -s usr/sbin %{buildroot}/sbin
ln -s usr/lib %{buildroot}/lib

%if "%{_lib}" == "lib64"
ln -s usr/lib64 %{buildroot}/lib64
%endif

# Compatibility paths for runtime-managed directories.
ln -s ../run %{buildroot}/var/run
ln -s ../run/lock %{buildroot}/var/lock

%files
%defattr(-,root,root)
# Root filesystem and mount-point directories.
%dir /boot
%dir /dev
%dir /etc
%dir /etc/opt
%dir /home
%dir /media
%dir /mnt
%dir /opt
%dir /proc
%dir /root
%dir /run
%dir /run/lock
%dir /srv
%dir /sys
%dir /tmp
%dir /usr
%dir /var

# usr-merge compatibility links.
 /bin
 /sbin
 /lib
%if "%{_lib}" == "lib64"
 /lib64
%endif

# Stable /usr hierarchy.
%dir %{_bindir}
%dir %{_includedir}
%dir /usr/lib
%if "%{_lib}" == "lib64"
%dir %{_libdir}
%endif
%dir %{_libexecdir}
%dir %{_sbindir}
%dir %{_datadir}
%dir %{_usrsrc}

# Locally administered software hierarchy.
%dir /usr/local
%dir /usr/local/bin
%dir /usr/local/etc
%dir /usr/local/games
%dir /usr/local/include
%dir /usr/local/lib
%dir /usr/local/man
%dir /usr/local/sbin
%dir /usr/local/share
%dir /usr/local/src

# Shared architecture-independent data hierarchy.
%dir %{_datadir}/doc
%dir %{_datadir}/info
%dir %{_datadir}/locale
%dir %{_datadir}/man
%dir %{_datadir}/man/man1
%dir %{_datadir}/man/man2
%dir %{_datadir}/man/man3
%dir %{_datadir}/man/man4
%dir %{_datadir}/man/man5
%dir %{_datadir}/man/man6
%dir %{_datadir}/man/man7
%dir %{_datadir}/man/man8
%dir %{_datadir}/misc
%dir %{_datadir}/terminfo
%dir %{_datadir}/zoneinfo

# Variable data hierarchy and compatibility links.
%dir /var/cache
%dir /var/lib
%dir /var/local
%dir /var/log
%dir /var/opt
%dir /var/spool
%dir /var/tmp
/var/run
/var/lock
