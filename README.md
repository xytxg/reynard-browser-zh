<img width="100" height="100" src="https://github.com/user-attachments/assets/1c42dda2-b778-4342-9f94-8f852c3ad652" />

# Reynard Browser ZH

基于 Firefox Gecko 的 iOS 浏览器，支持 Firefox 扩展、中文搜索和多窗口标签管理。本项目是 [Reynard Browser](https://github.com/minh-ton/reynard-browser) 的非官方简体中文维护分支，兼容目标为 iOS 13 及以上。

**[下载正式版](https://github.com/xytxg/reynard-browser-zh/releases/latest) · [安装指南](README.zh-CN.md) · [功能说明](docs/CLIENT.md) · [版本记录](CHANGELOG.md) · [构建状态](https://github.com/xytxg/reynard-browser-zh/actions)**

| 功能 | 使用方式 |
| --- | --- |
| 首页与搜索 | 直接切换搜索引擎，中文输入法选词时暂停补全。 |
| 标签管理 | 按标题、域名或路径搜索，筛选重复页面和正在播放音频的标签。 |
| 资料库 | 搜索设置项，按下载状态、文件名或来源网站查找文件。 |
| 隐私与更新 | 无痕标签不写入会话存档。应用内更新检查中文分支的发布包并校验 SHA-256。 |

普通侧载请选择 **Reynard.ipa**，签名时保留 App 扩展。TrollStore 和越狱环境请查看[安装说明](README.zh-CN.md)。测试构建与正式版可能存在差异，详见[分支维护记录](docs/FORK.md)。

> [!IMPORTANT]
> 本项目处于实验阶段。CI 编译通过不代表所有 iOS 设备或侧载方法均已实机验证；未签名安装包不能直接在普通 iOS 环境安装。源码来自原作者 [minh-ton/reynard-browser](https://github.com/minh-ton/reynard-browser)，相关署名及开源许可保持不变。

## English

**Reynard Browser ZH** is an independently maintained iOS client based on [Reynard Browser](https://github.com/minh-ton/reynard-browser). It combines the upstream Gecko port with a redesigned native start page, tab finder, searchable settings and download filters. The interface supports Simplified Chinese and English. Shipping builds target **iOS 13+**, with separate compilation checks against the **iOS 27 SDK**.

- Download the [latest tagged release](https://github.com/xytxg/reynard-browser-zh/releases/latest) or inspect [Actions](https://github.com/xytxg/reynard-browser-zh/actions). Releases provide unsigned packages for compatible signing or sideloading methods.
- Read the [Chinese installation guide](README.zh-CN.md) or the [bilingual fork notes](docs/FORK.md) for precise differences from upstream and current limitations.
- All core browser architecture and Gecko port work originate with the upstream project; this fork preserves that attribution.

Reynard uses Firefox Gecko, which can receive engine updates independently of the iOS version. This is especially useful on older devices. Add-on support and JIT availability depend on the device and installation method.

### Upstream screenshots · 上游界面存档

These images show the original upstream client. For the redesigned interface, see the [client guide](docs/CLIENT.md).

<table>
  <tr>
    <td>
      <img width=150 src="https://github.com/user-attachments/assets/62568ad7-c84c-4623-a560-f679c2a47755"><br>
    </td>
    <td>
      <img width=150 src="https://github.com/user-attachments/assets/4c43cda8-5451-4876-9556-2529a36e0e62"><br>
    </td>
    <td>
      <img width=150 src="https://github.com/user-attachments/assets/d213427d-c207-4129-82b4-a19b091072e0"><br>
    </td>
    <td>
      <img width=150 src="https://github.com/user-attachments/assets/f0e7b590-63be-44cf-87c2-c790c59bd915"><br>
    </td>
    <td>
      <img width=150 src="https://github.com/user-attachments/assets/6015bbc0-727c-4fca-9756-3ec3d256f162"><br>
    </td>
  </tr>
</table>

## Installation

The latest Simplified Chinese source builds are available on this repository's [Releases](https://github.com/xytxg/reynard-browser-zh/releases) page. These IPA files are unsigned and must be signed with a compatible sideloading method before installation. iOS 27 validates engine libraries before `main()` runs, so packaging normalizes the extensionless upstream `XUL` binary to `XUL.dylib` and rewrites its load commands for recursive signing tools. Please note that this project is still in beta, so expect bugs and missing features.

### Available builds

Every three-variant build produces the same package set as upstream:

| Package | Intended installation |
| --- | --- |
| `Reynard.ipa` | Standard unsigned build for a compatible signer such as AltStore or SideStore |
| `Reynard-TrollStore.tipa` | TrollStore / TrollStore Lite build with automatic JIT support |
| `Reynard-Jailbroken.ipa` | Jailbroken build, including the iOS 13 AppSync installation path; some components are switched off for libhooker-based jailbreaks |

The app and required native libraries are built with a minimum deployment target of iOS 13.0. CI also compiles the app with Xcode 27 and verifies the iOS 27 SDK load commands. Actual installation and JIT support still depend on the iOS version and signing method.

### TrollStore (iOS 14 - 16.6.1, 17.0)

For the best experience, I'd recommend sideloading Reynard via [TrollStore](https://github.com/opa334/TrollStore) using the `Reynard-TrollStore.tipa` build. This gives you automatic JIT enablement, better performance, and verified in-app updates that are handed to TrollStore through the share sheet.

> [!NOTE]
> - [palera1n](https://palera.in/) and [Dopamine](https://ellekit.space/dopamine/) users on an iOS version without TrollStore support should install [TrollStore Lite](https://havoc.app/package/trollstorelite) and sideload the `Reynard-TrollStore.tipa` build with it.
> -  `libhooker`-based jailbreaks, such as [Taurine](https://taurine.app/), should sideload the `Reynard-Jailbroken.ipa` build instead, either through TrollStore or the Jailbroken method below.

### AltStore or SideStore (iOS 17.4+)

You should use [AltStore](https://altstore.io/) or [SideStore](https://sidestore.io/) to sideload the `Reynard.ipa` build when TrollStore is not available, especially on newer iOS versions. Please note that you must select the **Keep App Extensions** option during installation, as Reynard relies on its extensions to function and will not work without them. 

Download the latest unsigned Chinese build from this repository's Releases page, then let AltStore or SideStore sign it while preserving App Extensions. The legacy upstream AltSource is not used for these Chinese maintenance builds.

### Default browser and external links

Reynard registers the `http` and `https` URL schemes, validates incoming links, and provides a **Settings → General → Default Browser** shortcut to the relevant iOS settings page. Cold-start and already-running link delivery both open the requested page in Reynard.

Apple treats `com.apple.developer.web-browser` as a managed entitlement. An unsigned IPA cannot carry signing entitlements, and a free AltStore/SideStore or personal provisioning profile cannot add this entitlement. Reynard only appears in the system browser list after it is signed with an Apple-approved profile containing the entitlement, or in a compatible system environment that preserves it. See Apple's [default-browser preparation guide](https://developer.apple.com/documentation/xcode/preparing-your-app-to-be-the-default-browser) and [entitlement reference](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.web-browser).

### Updates

**Settings → App Updates → Check for Updates** checks this repository's public GitHub Releases. Drafts and prereleases (such as manual `build-N` CI builds) are ignored. Reynard only accepts package links from this repository and verifies the downloaded IPA against its release SHA-256 file before presenting the share sheet. Because the IPA is unsigned, normal iOS installations must still hand it to AltStore, SideStore, or another compatible signer; iOS does not let a normally sandboxed app silently replace itself with an unsigned package. A TrollStore install downloads the release's `.tipa`, verifies it against its `.sha256` file, and then hands it to TrollStore through the share sheet; an unverified download URL is never passed to TrollStore. Older downloaded update packages are deleted when a new one is saved.

Release descriptions contain only the latest section from `CHANGELOG.md` and the matching SHA-256 sidecar link/hash. Installation details remain in this README.

> [!IMPORTANT]
> - **LiveContainer is not supported** due to its own limitations.
> - Sideloading methods that use a distribution certificate for signing are **not supported**.⁠
> - Other sideloading methods are **untested**, and **no support will be provided** for issues arising from them.

### Jailbroken (iOS 13+)

Sideload the `Reynard-Jailbroken.ipa` build using [Filza File Manager](https://www.tigisoftware.com/default/?page_id=78) with [AppSync Unified](https://github.com/akemin-dayo/AppSync) on a **jailbroken device**. You will also benefit from automatic JIT enablement and better performance.

## Building

> [!WARNING]
> Build instructions are included below for reference. Please be aware that I **do not** provide support for issues or errors encountered during the build process.

To build the project, you'll need Xcode, [Python 3](https://www.python.org/downloads/), [Rust and Cargo](https://doc.rust-lang.org/cargo/getting-started/installation.html), and [ldid](https://formulae.brew.sh/formula/ldid).

Clone the repository.

```bash
git clone --recursive https://github.com/xytxg/reynard-browser-zh
cd reynard-browser-zh
```

Download Gecko and apply patches.

```bash
./tools/development/update-gecko.sh
./tools/development/apply-patches.sh
```

Build dependencies and the Gecko engine.

```bash
./tools/development/build-deps.sh
./tools/development/build-gecko.sh
```

To run Reynard, open `Reynard.xcodeproj` in Xcode and build/run it from there.

### 简体中文与源码构建未签名 IPA

本分支包含简体中文界面、下载与会话安全修复，以及从 idevice、Gecko 和 Reynard
源码开始构建的 GitHub Actions 工作流。工作流不会下载或重新打包第三方现成 IPA。

详细的中文使用、构建、侧载说明及当前限制见 [README.zh-CN.md](README.zh-CN.md)。

## Notes

This project initially started out of curiosity. I wanted to see if I could get Gecko to run without the [BrowserEngineKit](https://developer.apple.com/documentation/browserenginekit) framework, so it could be further modified to run on iOS versions as far back as possible. I got it working, and since then, I’ve been focusing on developing engine patches for better UIKit integration, fixing bugs, and turning this into a full, usable browser.

If you’ve come across this repository and find it interesting, I’d love to get help or collaborate on it. I’m learning as I go here and don’t have much prior experience with iOS app development or with Gecko itself, so any contributions, feedback, or pointers would be greatly appreciated.

## Acknowledgements
- [LiveContainer](https://github.com/LiveContainer/LiveContainer): app extension handling and NSExtension usage.
- [StikDebug](https://github.com/StephenDev0/StikDebug) and [idevice](https://github.com/jkcoxson/idevice): pairing-based JIT enablement support.
- [TrollStore](https://github.com/opa334/TrollStore): spawning a binary as root and JIT enablement.
- [Amethyst-iOS](https://github.com/AngelAuraMC/Amethyst-iOS), [dolphin-ios](https://github.com/OatmealDome/dolphin-ios), [DukeX](https://github.com/MaftyManicEMU/DukeX), and [MeloNX](https://git.ryujinx.app/projects/MeloNX): Various utility functions, numerous private API usage, and JIT memory handling.
- [Pre-existing work](https://bugzilla.mozilla.org/show_bug.cgi?id=1882872) on bringing Gecko to iOS using BrowserEngineKit: most of the difficult engine integration. 

## License

This project is licensed under the [GNU General Public License v3.0](https://github.com/minh-ton/reynard-browser/blob/main/LICENSE), except for the `patches` directory containing the modifications to the Firefox Gecko engine and therefore is licensed under the [Mozilla Public License 2.0](https://github.com/minh-ton/reynard-browser/blob/main/LICENSE.firefox).
