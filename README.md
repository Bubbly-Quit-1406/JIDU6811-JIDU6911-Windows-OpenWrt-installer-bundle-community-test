# JIDU6811 / JIDU6911 OpenWrt Windows installer bundle

An unofficial, community-focused Windows bundle for installing the community OpenWrt 6J11 firmware on supported JIDU6811 and JIDU6911 routers.

## Important risk

**The installer skips the stock firmware backup. Flashing changes router firmware and is not reversible over the network. Recovery after a failed flash may require UART repair.** Use only on a router you own or are authorized to modify, and only if you accept this risk.

This portable launcher has been syntax-checked and its bundled images were hash-checked. The package has **not** been field-tested by us on a fresh stock router as a complete automated installer. Treat this as a community test release and report results. Do not describe it as guaranteed or brick-proof.

## Download and use

1. Download the ZIP attached to the latest GitHub Release and extract the whole folder.
2. Read `STEP-BY-STEP-GUIDE.txt`.
3. Run `Run-JIDU6811.cmd` or `Run-JIDU6911.cmd` for the model printed on the router label.
4. Follow the prompts exactly. The PC must be wired directly to a yellow LAN port, with Wi-Fi off, when the installer asks. Leave the blue WAN port empty and keep power connected.
5. On success, open `http://192.168.1.1` and immediately set the OpenWrt root password.

The package includes the firmware images. On first use it may download Python and a small Python dependency into the package folder. Internet access is needed for those downloads. Windows 10/11 64-bit, administrator approval, and a stock router that has completed setup are required.

The installer handles the firmware installation only. Wi-Fi/AP or repeater setup, NAS setup, phone tethering, and management-IP changes are separate tasks.

## Password and privacy notes

No personal Windows, Airtel Wi-Fi, or JIDU password is embedded in the launcher. The stock JIDU admin password is requested at run time only if needed and is not saved to the package. A new SSH key is created in the package's `keys` folder; never publish a package folder after it has been run, because that folder may then contain the private key. The release ZIP is the clean copy intended for downloads.

Before posting error screenshots, hide Wi-Fi passwords, SSIDs, serial numbers, MAC addresses, and any other account details. Do not post your private key.

## Source, license, and attribution

The unlock and flashing helper is based on [`wpfyorg/idu-unlock`](https://github.com/wpfyorg/idu-unlock) and its `fw-2026.10` helper/image manifest. Its included license is PolyForm Noncommercial 1.0.0; see `idu-unlock/LICENSE` before reusing or redistributing. This bundle is not affiliated with Jio, OpenWrt, or the router manufacturer.

Changes in this bundle include model-specific launchers, local-folder setup, a plain-language installation guide, and hiding the router password in a failed-login message. Please report issues with the exact model, stock firmware version, and the full installer output after redacting personal details.
