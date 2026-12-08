# Shared NTFS storage (games + bulk data)

The desktop has two NTFS drives shared with Windows:

| Mount | Device | UUID | Purpose |
| --- | --- | --- | --- |
| `/mnt/external-storage` | `/dev/sdb1` | `A810C8EA10C8C114` | 1.8 TB USB SSD, label `External Storage`, Steam/game storage |
| `/mnt/cold-storage` | `/dev/sda1` | `78E2938CE2934CEE` | 1 TB HDD, label `Cold Storage`, bulk data and HomeLab |

Mount points are named after the Windows volume labels (`External Storage`,
`Cold Storage`) so it is obvious which drive is which.

Mount definitions live in `nixos/hosts/desktop/storage.nix`. That file also
declares the `/mnt/cold-storage/HomeLab` directories used by Docker Compose.

## Why `ntfs3` and not `ntfs-3g`

Linux has two NTFS implementations:

- **`ntfs3`** — the in-kernel driver. Fast, read-write, used by these mounts.
- **`ntfs-3g`** — the older FUSE driver. Slower, but it ships `mkntfs`,
  `ntfsfix`, `ntfslabel`, and `ntfsresize`.

`hosts/desktop/storage.nix` enables:

```nix
boot.supportedFilesystems = [ "ntfs" ];
```

`modules/apps/gui.nix` installs `ntfs3g` so GParted can create, repair, and
inspect NTFS volumes. The mounts themselves use the kernel driver.

## Formatting a drive with GParted

GParted hides NTFS unless `mkntfs` is on its `PATH`. After a rebuild with
`ntfs3g` installed:

1. **Close and reopen GParted** (a running instance keeps the old `PATH`).
2. Select the disk, then **Device → Create Partition Table → GPT**.
3. Right-click the unallocated space → **New**.
4. Set the file system to **ntfs**, give it a label, use the full size.
5. Click the green checkmark → **Apply**.

Formatting erases the whole disk. Confirm the device and size first.

## Finding UUIDs

```bash
lsblk -f
# or
sudo blkid /dev/sdX1
```

Always mount by UUID, not `/dev/sdX`, because device letters change.

## Declarative mount

The pattern used for both drives:

```nix
fileSystems."/mnt/external-storage" = {
  device = "/dev/disk/by-uuid/A810C8EA10C8C114";
  fsType = "ntfs3";
  options = [
    "uid=1000"
    "gid=100"
    "umask=022"
    "iocharset=utf8"
    "nofail"
    "x-systemd.automount"
    "x-systemd.device-timeout=10s"
  ];
};
```

What the options do:

| Option | Meaning |
| --- | --- |
| `uid=1000` `gid=100` | Files belong to `rambeau:users` instead of root. |
| `umask=022` | Directories/files get normal `755` permissions, with exec bits. |
| `iocharset=utf8` | Correct Unicode filenames. |
| `nofail` | Boot continues if the drive is unplugged. |
| `x-systemd.automount` | Mount on first access instead of blocking boot. |
| `x-systemd.device-timeout=10s` | Fail fast if the device is missing. |

After a switch, access the directory once to trigger the mount:

```bash
ls /mnt/external-storage
findmnt /mnt/external-storage
```

## HomeLab directories

All persistent Docker data lives on cold storage:

```text
/mnt/cold-storage/HomeLab/
├── unsloth/
├── comfyui/
└── n8n/
```

`storage.nix` creates these with `systemd.tmpfiles.rules`. The leading `-`
means boot continues if the drive is missing. Do not add ownership options to
those tmpfiles rules: NTFS ownership comes from the mount, and `chown` on NTFS
does not behave like a normal Linux filesystem.

### NTFS caveats for containers

Two container workloads are the fragile part of storing data on NTFS:

- **n8n SQLite** — SQLite locking can fail or corrupt on network/foreign
  filesystems.
- **ComfyUI `custom_venv`** — Python venvs use symlinks and executable bits
  that NTFS does not always preserve.

If either misbehaves, move only that directory to a Docker named volume or a
Btrfs path, then update the bind mount in `nixos/HomeLab/compose.yaml`. Keep
backups of the n8n data directory and its encryption key.

## udiskie vs declarative mounts

udiskie is still useful for random USB sticks and SD cards. It mounts them
under `/run/media/rambeau/<label>`.

For permanent drives, declarative mounts are better because:

- the path never changes (Steam stores library paths)
- they work without a graphical session
- mount options are fixed and reproducible

udisks2/udiskie ignore drives already mounted by `/etc/fstab`, so the two
systems do not fight.

## Windows side

Disable Fast Startup and hibernation, or Windows leaves the NTFS volume
"dirty" and Linux may mount it read-only or refuse to mount:

```powershell
powercfg /h off
```

Also uncheck **Control Panel → Power Options → Choose what the power buttons
do → Turn on fast startup**.

## Steam and Proton on the NTFS SSD

Steam on Linux does not officially support NTFS libraries. With `ntfs3` it
often works, but keep these points in mind:

1. Add the library on Linux: **Steam → Settings → Storage → Add Drive**, then
   pick `/mnt/external-storage/Games/Steam`.
2. **Proton prefixes are the usual breakage.** Keep `compatdata` on Btrfs and
   symlink it into the NTFS library:

   ```bash
   rm -rf /mnt/external-storage/Games/Steam/steamapps/compatdata
   ln -s ~/.local/share/Steam/steamapps/compatdata \
         /mnt/external-storage/Games/Steam/steamapps/compatdata
   ```

   Adjust the path if your library folder has a different name.
3. Native Linux games are safer on the internal Btrfs disk.
4. Anti-cheat games still will not run on Linux, regardless of filesystem.

## Growing the HDD filesystem to the full partition

After formatting, check that the filesystem fills the partition:

```bash
df -h /mnt/cold-storage
sudo ntfsresize --info --force /dev/sda1
```

If `Current volume size` is smaller than `Current device size`, growing is
non-destructive and keeps the data, but back up anything important first:

```bash
sudo umount /mnt/cold-storage
sudo ntfsresize /dev/sda1
ls /mnt/cold-storage                # remount via automount
```

Never shrink an NTFS filesystem while it is mounted.

> **Note:** reformatting a drive in Windows (or anywhere else) generates a new
> UUID and label. If a mount starts failing after booting Windows, run
> `lsblk -f` and update the UUID in `hosts/desktop/storage.nix`.

## Troubleshooting

### NTFS mounts read-only or says the volume is dirty

Boot Windows and shut it down properly with Fast Startup disabled. As a last
resort from Linux:

```bash
sudo umount /mnt/cold-storage
sudo ntfsfix /dev/sda1
```

`ntfsfix` is not a full repair; Windows `chkdsk` is safer for real corruption.

### Permission denied

Check the mount options include `uid=1000,gid=100,umask=022`:

```bash
findmnt -no OPTIONS /mnt/cold-storage
```

### Automount does not trigger

```bash
systemctl list-units 'mnt-*.automount'
systemctl status 'mnt-external\x2dstorage.automount'
ls /mnt/external-storage
findmnt /mnt/external-storage
```

Systemd escapes the hyphen in `external-storage` as `\x2d` in unit names.

### Containers cannot write to HomeLab data

```bash
ls -ld /mnt/cold-storage/HomeLab /mnt/cold-storage/HomeLab/comfyui/custom_venv
findmnt -no OPTIONS /mnt/cold-storage
```

The NTFS mount must report `uid=1000,gid=100`. If it does not, fix the mount
options and remount before changing container ownership.

### `nixos-rebuild switch` fails with "Unit ...mount is masked"

An interrupted switch can leave runtime masks on the boot/Nix mounts, which
also makes `/nix/store` read-only and stops `nix-daemon`. Recover with:

```bash
sudo systemctl unmask --runtime nix.mount nix-store.mount boot.mount home.mount
sudo mount -o remount,rw /nix/store
sudo systemctl restart nix-daemon.socket
```

Then retry the switch.

### Unplug safely

Stop the containers that use the drive first:

```bash
cd /etc/nixos/HomeLab
docker compose down
```

Then:

```bash
udisksctl unmount -b /dev/sda1
# or
sudo umount /mnt/cold-storage
```

## Safety notes

- Keep backups of the bulk data and the n8n encryption key.
- Before formatting, verify the device with `lsblk -f` and `df -h`.
- Reformatting changes the NTFS UUID; update the mount if it stops working.
- Prefer `nofail` and automount for removable drives so a missing disk cannot
  block boot.
- Stop Compose before unmounting cold storage.
