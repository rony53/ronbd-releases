# RonBD releases

RonBD is a hosting control panel for Ubuntu servers. This repository holds only the signed release downloads, the
installer and the public release keys. The source code is private.

## Install (Ubuntu 24.04, x86_64, fresh server, as root)

```bash
apt update && apt install -y curl openssh-client
curl -fsSL https://raw.githubusercontent.com/rony53/ronbd-releases/main/install.sh | bash
```

The installer downloads the latest release, verifies its OpenSSH signature against `release_signers` and its
SHA-256 checksum, then installs. The admin password is printed once: save it.

## Update

Open **Update RonBD** in the panel and press **Update**, or on the server:

```bash
systemctl stop ronbd-api ronbd-agent && curl -fsSL https://raw.githubusercontent.com/rony53/ronbd-releases/main/install.sh | bash -s -- --force
```

## Support

Open an issue in this repository.

## License

Proprietary. See [LICENSE](LICENSE).
