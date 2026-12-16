# Install the Razorpay CLI

The Razorpay CLI lets you interact with Razorpay APIs directly from your terminal. Use it to test integrations, trigger events, manage resources and automate workflows in your CI/CD pipelines.

To install the Razorpay CLI, you must complete the following actions:

1. [Download and Install the Binary](#step-1-download-and-install-the-binary)
2. [Configure Your API Credentials](#step-2-configure-your-api-credentials)

## Step 1: Download and Install the Binary

### Quick Install (macOS and Linux)

Run the install script to automatically detect your OS and architecture, download the latest binary, verify the release signature and SHA-256 checksum, and install it to `~/.local/bin`:

```bash
curl -fsSL https://razorpay.com/cli/latest/install.sh | bash
```

The script needs `curl`, `tar`, `openssl`, and `sha256sum` or `shasum`, all of which ship with macOS and mainstream Linux distributions. It verifies the checksum manifest against the Razorpay CLI release signing key using `openssl`, then verifies the archive against that manifest, and refuses to install if either check fails. The key embedded in the script can be compared with [`release-signing-key.pub.pem`](https://github.com/razorpay/razorpay-cli/blob/master/release-signing-key.pub.pem) in the repository.

### Homebrew (macOS)

```bash
brew install razorpay/razorpay-cli/razorpay
```

### Scoop (Windows)

```powershell
scoop bucket add razorpay https://github.com/razorpay/scoop-razorpay-cli.git && scoop install razorpay
```

### macOS

1. Download the binary that matches your CPU architecture.

   | Architecture | Download |
   |---|---|
   | Apple Silicon | [razorpay_mac-os_arm64.tar.gz](https://razorpay.com/cli/latest/razorpay_mac-os_arm64.tar.gz) |
   | Intel | [razorpay_mac-os_x86_64.tar.gz](https://razorpay.com/cli/latest/razorpay_mac-os_x86_64.tar.gz) |

   Or download using curl:

   **Apple Silicon:**
   ```bash
   curl -fsSL -O https://razorpay.com/cli/latest/razorpay_mac-os_arm64.tar.gz
   ```

   **Intel:**
   ```bash
   curl -fsSL -O https://razorpay.com/cli/latest/razorpay_mac-os_x86_64.tar.gz
   ```

2. Verify the checksum before extracting. The manifest lists the versioned file name, so compare against the entry for your architecture.

   ```bash
   curl -fsSL https://razorpay.com/cli/latest/razorpay-mac-checksums.txt
   shasum -a 256 razorpay_mac-os_<arch>.tar.gz
   ```

   The two SHA-256 values must match. If they do not, delete the download and do not continue.

3. Extract the archive.

   ```bash
   tar -xvf razorpay_mac-os_<arch>.tar.gz
   ```

4. Make the binary executable and remove the macOS quarantine attribute.

   ```bash
   chmod +x ./razorpay
   xattr -d com.apple.quarantine ./razorpay
   ```

5. Move the binary to your execution path.

   ```bash
   sudo mv razorpay /usr/local/bin/
   ```

6. Verify the installation.

   ```bash
   razorpay --version
   ```

---

### Linux

1. Download the binary that matches your architecture and preferred package format.

   | Architecture | Format | Download |
   |---|---|---|
   | x86-64 | tar.gz | [razorpay_linux_x86_64.tar.gz](https://razorpay.com/cli/latest/razorpay_linux_x86_64.tar.gz) |
   | ARM64 | tar.gz | [razorpay_linux_arm64.tar.gz](https://razorpay.com/cli/latest/razorpay_linux_arm64.tar.gz) |
   | x86-64 | deb | [razorpay_linux_amd64.deb](https://razorpay.com/cli/latest/razorpay_linux_amd64.deb) |
   | ARM64 | deb | [razorpay_linux_arm64.deb](https://razorpay.com/cli/latest/razorpay_linux_arm64.deb) |
   | x86-64 | rpm | [razorpay_linux_amd64.rpm](https://razorpay.com/cli/latest/razorpay_linux_amd64.rpm) |
   | ARM64 | rpm | [razorpay_linux_arm64.rpm](https://razorpay.com/cli/latest/razorpay_linux_arm64.rpm) |

   Or download using curl. Each command saves the file under its published name; nothing is installed yet.

   **x86-64 (tar.gz):**
   ```bash
   curl -fsSL -O https://razorpay.com/cli/latest/razorpay_linux_x86_64.tar.gz
   ```

   **ARM64 (tar.gz):**
   ```bash
   curl -fsSL -O https://razorpay.com/cli/latest/razorpay_linux_arm64.tar.gz
   ```

   **x86-64 (deb):**
   ```bash
   curl -fsSL -O https://razorpay.com/cli/latest/razorpay_linux_amd64.deb
   ```

   **ARM64 (deb):**
   ```bash
   curl -fsSL -O https://razorpay.com/cli/latest/razorpay_linux_arm64.deb
   ```

   **x86-64 (rpm):**
   ```bash
   curl -fsSL -O https://razorpay.com/cli/latest/razorpay_linux_amd64.rpm
   ```

   **ARM64 (rpm):**
   ```bash
   curl -fsSL -O https://razorpay.com/cli/latest/razorpay_linux_arm64.rpm
   ```

2. Verify the checksum of the file you downloaded before installing it. The manifest lists each file under its versioned name, for example `razorpay_1.0.10_linux_amd64.deb`; find the line for your architecture and format.

   ```bash
   curl -fsSL https://razorpay.com/cli/latest/razorpay-linux-checksums.txt
   sha256sum razorpay_linux_<arch>.<format>
   ```

   The two SHA-256 values must match. If they do not, delete the download and do not continue.

3. Install the verified file.

   For `tar.gz`:

   ```bash
   tar -xvf razorpay_linux_<arch>.tar.gz
   sudo mv razorpay /usr/local/bin/
   ```

   For `deb` (Debian and Ubuntu):

   ```bash
   sudo dpkg -i razorpay_linux_<arch>.deb
   ```

   For `rpm` (RHEL, Fedora and Amazon Linux):

   ```bash
   sudo rpm -i razorpay_linux_<arch>.rpm
   ```

4. Verify the installation.

   ```bash
   razorpay --version
   ```

---

### Windows

1. Download the binary that matches your architecture.

   | Architecture | Download |
   |---|---|
   | x86-64 | [razorpay_windows_x86_64.zip](https://razorpay.com/cli/latest/razorpay_windows_x86_64.zip) |
   | x86 (32-bit) | [razorpay_windows_i386.zip](https://razorpay.com/cli/latest/razorpay_windows_i386.zip) |

   Or download using curl in PowerShell:

   **x86-64:**
   ```powershell
   curl.exe -fsSL -o razorpay_windows_x86_64.zip https://razorpay.com/cli/latest/razorpay_windows_x86_64.zip
   ```

   **x86 (32-bit):**
   ```powershell
   curl.exe -fsSL -o razorpay_windows_i386.zip https://razorpay.com/cli/latest/razorpay_windows_i386.zip
   ```

2. Verify the checksum before extracting. The manifest lists the versioned file name, so compare against the entry for your architecture.

   ```powershell
   curl.exe -fsSL https://razorpay.com/cli/latest/razorpay-windows-checksums.txt
   (Get-FileHash razorpay_windows_<arch>.zip -Algorithm SHA256).Hash.ToLower()
   ```

   The two SHA-256 values must match. If they do not, delete the download and do not continue.

3. Extract the archive.

   Open PowerShell in the folder where you downloaded the file and run:

   ```powershell
   Expand-Archive razorpay_windows_<arch>.zip -DestinationPath .
   ```

4. Add the binary to your Path environment variable.

   1. Open **System Properties** > **Environment Variables**.
   2. Under **System variables**, select **Path** > **Edit** > **New**.
   3. Add the folder path where `razorpay.exe` is located.
   4. Click **OK** to save the changes.

5. Verify the installation.

   Open a new terminal and run:

   ```bash
   razorpay --version
   ```

---

## Step 2: Configure Your API Credentials

After installing the CLI, configure it with your API credentials to start making requests. Generate your keys from the [Razorpay Dashboard](https://dashboard.razorpay.com/app/keys).

You can configure credentials in two ways:

**Option 1: Pass credentials directly in the command**

```bash
razorpay configure --key-id rzp_test_xxxxxxxxxxxx --key-secret xxxxxxxxxxxxxxxxxxxx
```

**Option 2: Use the interactive prompt**

Run the command without arguments and enter your credentials when prompted:

```bash
razorpay configure
```

```
Enter your Razorpay Key ID: rzp_test_xxxxxxxxxxxx
Enter your Razorpay Key Secret: xxxxxxxxxxxxxxxxxxxx
```

> **Test Mode and Live Mode**
>
> The CLI supports both Test Mode and Live Mode keys. Use Test Mode keys (prefixed with `rzp_test_`) while building and testing your integration.

> **Verify Your Setup**
>
> Once configured, run `razorpay --version` to confirm the CLI is installed and ready to use.

## Related Information

- [Authentication](https://razorpay.com/docs/api/authentication/)
- [Sandbox Setup](https://razorpay.com/docs/api/sandbox-setup/)
- [API Reference Guide](https://razorpay.com/docs/api/)
