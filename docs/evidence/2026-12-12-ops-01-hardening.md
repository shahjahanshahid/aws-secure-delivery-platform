# Evidence: ops-01 admin host hardening

- **Milestone / issue:** M0 / [#11](https://github.com/shahjahanshahid/aws-secure-delivery-platform/issues/11)
- **Date (UTC):** 2026-12-12
- **Environment:** ops host
- **Commit:** not applicable (host state)
- **PR or CI run:** not applicable
- **Result:** pass

## What is being proven

The admin host `ops-01`, which holds SSH keys and future cloud sessions, keeps them safe if it is lost or stolen: the disk is encrypted with LUKS2, Secure Boot is on, and SSH accepts keys only.

## Disk encryption

Actual (snap loop devices trimmed):

```text
$ grep PRETTY_NAME /etc/os-release; uname -r
PRETTY_NAME="Ubuntu 26.04.1 LTS"
7.0.0-44-generic
$ lsblk -o NAME,TYPE,FSTYPE,SIZE,MOUNTPOINTS
NAME                        TYPE  FSTYPE        SIZE MOUNTPOINTS
nvme0n1                     disk              953.9G
├─nvme0n1p1                 part  vfat            1G /boot/efi
├─nvme0n1p2                 part  ext4            2G /boot
└─nvme0n1p3                 part  crypto_LUKS 950.8G
  └─dm_crypt-0              crypt LVM2_member 950.8G
    └─ubuntu--vg-ubuntu--lv lvm   ext4          100G /
$ sudo cryptsetup status dm_crypt-0
/dev/mapper/dm_crypt-0 is active and is in use.
  type:    LUKS2
  cipher:  aes-xts-plain64
  keysize: 512 [bits]
  key location: keyring
  device:  /dev/nvme0n1p3
$ sudo cryptsetup luksDump /dev/nvme0n1p3 | grep -E '^Version|^Keyslots|^  [0-9]+: luks2|Cipher:|PBKDF:'
Version:        2
Keyslots:
  0: luks2
        Cipher:     aes-xts-plain64
        PBKDF:      argon2id
  1: luks2
        Cipher:     aes-xts-plain64
        PBKDF:      argon2id
```

Everything except the EFI and `/boot` partitions sits inside the encrypted volume. The two key slots hold the passphrase and a recovery key, both stored outside the host.

## Test: disk passphrase

```text
$ sudo cryptsetup open --test-passphrase --tries 1 /dev/nvme0n1p3
No key available with this passphrase.
exit=2
$ sudo cryptsetup open --test-passphrase --tries 1 /dev/nvme0n1p3
exit=0
```

A wrong passphrase was refused and the correct one accepted. `--test-passphrase` checks a passphrase without unlocking anything.

## Secure Boot

```text
$ mokutil --sb-state
SecureBoot enabled
```

## Test: SSH accepts keys only

Effective server settings:

```text
$ sudo sshd -T | grep -E "^(pubkeyauthentication|passwordauthentication|kbdinteractiveauthentication|permitrootlogin|permitemptypasswords) "
permitrootlogin prohibit-password
pubkeyauthentication yes
passwordauthentication no
kbdinteractiveauthentication no
permitemptypasswords no
```

From the operator workstation (user and address replaced):

```text
> ssh <user>@<ops-01> "echo key-login-ok"
key-login-ok
exit=0
> ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password,keyboard-interactive <user>@<ops-01>
<user>@<ops-01>: Permission denied (publickey).
exit=255
```

Key login works. With keys turned off, the server offers no other method and refuses the login.

## Limitations

- Disk encryption protects data while the host is powered off. A running, unlocked host is protected only by its login and SSH controls.
- Secure Boot is shown by its state. Booting an unsigned kernel to prove the refusal was not attempted.
- `permitrootlogin` is `prohibit-password`, so root cannot log in with a password. It is set to `no` in M1 when the host baseline moves into Ansible.
