<div align="center">

<img src="./assets/kuromi-banner.svg" alt="Rafael Sem W (@FaelSemW) — Kuromi Lab Banner" width="100%" />

<br /><br />

<a href="#-featured-open-source-portfolio"><img src="https://img.shields.io/badge/Portfolio-Open_Source-A855F7?style=for-the-badge&logo=github&logoColor=white" alt="Portfolio" /></a>
<a href="#-kuromis-contribution-run"><img src="https://img.shields.io/badge/Kuromi_Run-Contributions-FF5CA8?style=for-the-badge&logo=githubactions&logoColor=white" alt="Kuromi Run" /></a>
<a href="#-telemetry--code-dna"><img src="https://img.shields.io/badge/Telemetry-Code_DNA-7C3AED?style=for-the-badge&logo=rust&logoColor=white" alt="Telemetry" /></a>
<a href="https://buymeacoffee.com/rafaelsemw"><img src="https://img.shields.io/badge/Buy_Me_a_Coffee-Support-FF5CA8?style=for-the-badge&logo=buymeacoffee&logoColor=white" alt="Buy Me a Coffee" /></a>

</div>

---

### 🖤 About Me

```toml
[profile]
name     = "Rafael Sem W"
handle   = "@FaelSemW"
vibe     = "Dark Aesthetic · Kuromi Energy · High-FPS Obsession"
focus    = ["Direct3D 12 Compatibility", "HLSL Shaders & DXIL", "Rust & Tauri v2 Native Apps"]
fuel     = "Late-night debugging & iced coffee"
```

I build **low-level Windows graphics layers, HLSL shader translation tooling, and snappy native desktop/mobile apps** in Rust and JavaScript. When I'm not chasing frame pacing, VRAM budgets, or shader compilation glitches, I'm crafting clean native interfaces with dark goth-neon personality.

---

### ⚡ Kuromi's Contribution Run

> *Watch Kuromi sprint across the 53-week grid — leaping over active commit weeks and lighting them up in neon pink.*

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./dist/kuromi-contrib-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset="./dist/kuromi-contrib-light.svg" />
    <img src="./dist/kuromi-contrib-dark.svg" alt="Kuromi running across FaelSemW's contribution graph" width="100%" />
  </picture>
</div>

---

### 🗂️ Featured Open-Source Portfolio

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🎮 <a href="https://github.com/FaelSemW/Rafx-Nvidia">Rafx-Nvidia</a></h3>
      <p>
        <img src="https://img.shields.io/badge/HLSL-FF5CA8?style=flat-square" alt="HLSL" />
        <img src="https://img.shields.io/badge/Rust-A855F7?style=flat-square" alt="Rust" />
        <img src="https://img.shields.io/badge/Direct3D_12-7C3AED?style=flat-square" alt="D3D12" />
        <img src="https://img.shields.io/badge/GPL--3.0-1F1633?style=flat-square" alt="GPL-3.0" />
      </p>
      <p>
        <strong>Native Xbox Series X|S compatibility layer for Windows PCs (NVIDIA / D3D12 Edition).</strong><br />
        Executes native x86-64 binaries while translating console OS/WinRT/XDK calls and RDNA2 shaders directly into PC DXIL.
      </p>
      <ul>
        <li>Unified single-EXE GUI launcher &amp; bundled shader overrides</li>
        <li>Hardware DXR 1.1+ Ray Tracing &amp; Mesh Shaders</li>
        <li>Supports DLSS / DLAA / Reflex / Frame Gen, FSR &amp; XeSS</li>
      </ul>
      <p>
        <a href="https://github.com/FaelSemW/Rafx-Nvidia/releases/latest"><strong>Latest Release →</strong></a>
      </p>
    </td>
    <td width="50%" valign="top">
      <h3>🔥 <a href="https://github.com/FaelSemW/Rafx-AMD">Rafx-AMD</a></h3>
      <p>
        <img src="https://img.shields.io/badge/HLSL-FF5CA8?style=flat-square" alt="HLSL" />
        <img src="https://img.shields.io/badge/Rust-A855F7?style=flat-square" alt="Rust" />
        <img src="https://img.shields.io/badge/Radeon_FSR-EC4899?style=flat-square" alt="FSR" />
        <img src="https://img.shields.io/badge/GPL--3.0-1F1633?style=flat-square" alt="GPL-3.0" />
      </p>
      <p>
        <strong>Dedicated Windows edition of RAFx tuned for AMD Radeon hardware.</strong><br />
        Ships a streamlined single launcher with an out-of-the-box Series S profile tailored for Radeon GPUs like the RX 7600.
      </p>
      <ul>
        <li>1080p Series S baseline with FidelityFX Super Resolution (FSR)</li>
        <li>Tuned 2,500 MB streaming budget &amp; 30 FPS pacing stability</li>
        <li>Zero-hassle unified launcher &amp; diagnostic logging</li>
      </ul>
      <p>
        <a href="https://github.com/FaelSemW/Rafx-AMD/releases/latest"><strong>Latest Release →</strong></a>
      </p>
    </td>
  </tr>
  <tr>
    <td colspan="2" valign="top">
      <h3>🃏 <a href="https://github.com/FaelSemW/cartinha-ios">cartinha-ios</a></h3>
      <p>
        <img src="https://img.shields.io/badge/Rust-A855F7?style=flat-square" alt="Rust" />
        <img src="https://img.shields.io/badge/Tauri_v2-C084FC?style=flat-square" alt="Tauri v2" />
        <img src="https://img.shields.io/badge/JavaScript-FBBF24?style=flat-square" alt="JavaScript" />
        <img src="https://img.shields.io/badge/iOS_%26_Desktop-FF5CA8?style=flat-square" alt="iOS & Desktop" />
      </p>
      <p>
        <strong>Cross-platform native client &amp; Quick Trade enhancement suite for <a href="https://cartinha.net/">cartinha.net</a>.</strong><br />
        Built with Rust (Tauri v2) and a shared JS/CSS enhancement layer, keeping 100% of the official site experience while adding power-user native tools.
      </p>
      <ul>
        <li><strong>Quick Trade (Beta):</strong> Safe queued trading with wishlist cross-matching, catalog search, and rate-limit awareness</li>
        <li><strong>iOS &amp; Desktop Ready:</strong> Automated macOS GitHub Actions IPA builds + Windows sideloading helper (<code>instalar-iphone.ps1</code>)</li>
        <li><strong>Native UX:</strong> Discord-style frameless titlebar, <code>Ctrl+K</code> Quick Switcher, Split-View chat, Windows toast notifications &amp; tray auto-claim</li>
      </ul>
      <p>
        <a href="https://github.com/FaelSemW/cartinha-ios/releases/latest"><strong>Latest IPA Release →</strong></a>
      </p>
    </td>
  </tr>
</table>

---

### 🛠️ Tech Stack & Tooling

<div align="center">

![Rust](https://img.shields.io/badge/Rust-0D0B14?style=for-the-badge&logo=rust&logoColor=FF5CA8)
![HLSL](https://img.shields.io/badge/HLSL_%2F_DXIL-0D0B14?style=for-the-badge&logo=nvidia&logoColor=A855F7)
![Direct3D 12](https://img.shields.io/badge/Direct3D_12-0D0B14?style=for-the-badge&logo=windows&logoColor=C084FC)
![C++](https://img.shields.io/badge/C%2B%2B-0D0B14?style=for-the-badge&logo=cplusplus&logoColor=FF5CA8)
![Tauri](https://img.shields.io/badge/Tauri_v2-0D0B14?style=for-the-badge&logo=tauri&logoColor=FBBF24)
![JavaScript](https://img.shields.io/badge/JavaScript-0D0B14?style=for-the-badge&logo=javascript&logoColor=FBBF24)
![PowerShell](https://img.shields.io/badge/PowerShell-0D0B14?style=for-the-badge&logo=powershell&logoColor=60A5FA)
![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-0D0B14?style=for-the-badge&logo=githubactions&logoColor=C084FC)

</div>

---

### 📊 Telemetry & Code DNA

<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./dist/kuromi-stats-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset="./dist/kuromi-stats-light.svg" />
    <img src="./dist/kuromi-stats-dark.svg" alt="FaelSemW GitHub Telemetry & Code DNA" width="100%" />
  </picture>
</div>

---

### ☕ Support My Work

<div align="center">
  <a href="https://buymeacoffee.com/rafaelsemw">
    <img src="./assets/kuromi-coffee.svg" alt="Buy Me a Coffee — Rafael Sem W" width="100%" />
  </a>
</div>
