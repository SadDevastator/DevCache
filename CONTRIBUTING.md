# Contributing to DevCache

Thank you for your interest in contributing to DevCache!

## How to Contribute

### Reporting Issues

- Check existing issues first to avoid duplicates
- Use the issue template when available
- Include your system information (Arch Linux version, kernel, etc.)
- Provide steps to reproduce the issue

### Submitting Changes

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Make your changes
4. Test thoroughly on Arch Linux
5. Commit with clear messages (`git commit -m 'Add amazing feature'`)
6. Push to your branch (`git push origin feature/amazing-feature`)
7. Open a Pull Request

### Code Style

- Shell scripts should pass `shellcheck`
- Use consistent indentation (4 spaces for shell scripts)
- Add comments for complex logic
- Follow existing naming conventions

### Adding New Cache Services

To add a new cache service:

1. Create a systemd unit file in `systemd/`
2. Add configuration in `config/<service-name>/`
3. Update `scripts/install.sh` with installation logic
4. Update `scripts/status.sh` to show the new service
5. Create a client configuration helper in `scripts/configure-<tool>.sh`
6. Update `README.md` with documentation
7. Add the service to `cache.target`

### Testing

Before submitting:

- Test installation on a clean Arch Linux system
- Verify all services start correctly
- Test client configurations
- Ensure uninstallation works cleanly

## Development Setup

```bash
# Clone the repository
git clone <repo-url>
cd devcache

# Test installation (use a VM or container)
sudo ./scripts/install.sh

# Check status
./scripts/status.sh
```

## Questions?

Open an issue for questions or discussions about the project.
