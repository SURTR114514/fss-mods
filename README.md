# LuoTianYi's Fortune Summoners mods

[English](#english) · [日本語](#日本語) · [中文](#中文)

A mod source for the [SotES Mod Loader](https://github.com/Francesco149/sotes-mod-loader). Add this address in its launcher:

```
https://raw.githubusercontent.com/SURTR114514/fss-mods/main/registry.json
```

## English

Unofficial fan mods for **Fortune Summoners Special Edition** on Steam (English 2.0002e, Japanese 2.0002j, build 27429345) with **SotES Mod Loader 0.2.4 or newer**, on Windows. These are preview versions. The older 2012 edition is not supported.

| Mod | What it does |
|---|---|
| Louise (`MagicStoneLouise`) | A fourth playable character: a rock mage with 15 skills and 17 outfits, who also fights on her own as an ally. [Pictures and details](docs/louise.md) |
| HD Text and Pictures (`MagicStoneHD`) | Sharp text, font choice, portraits, F2 medicine tag |
| Item Icons (`LUO_FinePixel`) | Redrawn icons for 294 of the 306 bag items |
| Boss Health Bars (`LUO_bossbar`) | A bar of its own for each of 12 main-story bosses |
| Monster Health Bars (`MagicStoneMonsterHP`) | Bars over wounded monsters. **Also install MagicStoneHD** |
| Smart Pet (`LUO_Smartpet`) | Chiffon collects nearby coins and drops |
| Widescreen Fixes (`MagicStoneWideFix`) | Missing school gate tiles, shifted TARGET marker |
| 60 fps Clock (`MagicStoneClock`) | Optional. Steadier timing for the `fps=60` setting; on as soon as it is installed |
| Debug Console (`LUO_console`) | Optional testing tool, opened with `~`. It can change your save |

### Install

1. **Back up your saves.** Quit the game. In Steam, right-click the game, choose Manage > Browse local files, and copy the `user` folder somewhere else. Mods installed this way share their saves with the original game.
2. Download the [SotES Mod Loader](https://github.com/Francesco149/sotes-mod-loader/releases/latest), unzip it, run `sotes-launcher.exe` and let it install the loader.
3. Open **Browse**, expand **Sources**, paste the address above and press **Add source**.
4. Press **Install** next to each mod you want, then start the game from the launcher.

The launcher does not install required mods for you: Monster Health Bars needs HD Text and Pictures.

### Important

- **Do not load or save a game that Louise has joined without her mod.** Before removing her, restore the `user` folder you backed up.
- Do not combine with other mods that change item icons.
- To report a problem, open an issue and attach `oss_modloader.log` from the game folder.

### Pictures

#### Louise

<img src="docs/images/MagicStoneLouise/party.png" width="640" alt="Louise and the party">

<img src="docs/images/MagicStoneLouise/uchoten.gif" width="640" alt="Uchoten">

**[All 15 skills, how to recruit her, equipment and controls](docs/louise.md)**

#### HD Text and Pictures

| Without | With |
|---|---|
| <img src="docs/images/MagicStoneHD/dialogue-off.png" width="420" alt="Dialogue off"> | <img src="docs/images/MagicStoneHD/dialogue-on.png" width="420" alt="Dialogue on"> |

| Without | With |
|---|---|
| <img src="docs/images/MagicStoneHD/menu-off.png" width="420" alt="Menu off"> | <img src="docs/images/MagicStoneHD/menu-on.png" width="420" alt="Menu on"> |

<img src="docs/images/MagicStoneHD/medicine-tag.png" width="640" alt="F2 medicine tag">

#### Item Icons

| Without | With |
|---|---|
| <img src="docs/images/LUO_FinePixel/bag-off.png" width="420" alt="Bag off"> | <img src="docs/images/LUO_FinePixel/bag-on.png" width="420" alt="Bag on"> |

#### Boss Health Bars

<img src="docs/images/LUO_bossbar/boss-1.png" width="640" alt="Boss health bar">

<img src="docs/images/LUO_bossbar/boss-2.png" width="640" alt="Boss health bar">

<img src="docs/images/LUO_bossbar/boss-3.png" width="640" alt="Boss health bar">

#### Monster Health Bars

<img src="docs/images/MagicStoneMonsterHP/monster-hp.png" width="640" alt="Monster health bars">

#### Smart Pet

<img src="docs/images/LUO_Smartpet/smart-pet.gif" width="640" alt="Chiffon collects coins">

#### Widescreen Fixes

| Without | With |
|---|---|
| <img src="docs/images/MagicStoneWideFix/gate-off.png" width="420" alt="School gate off"> | <img src="docs/images/MagicStoneWideFix/gate-on.png" width="420" alt="School gate on"> |

#### Debug Console

<img src="docs/images/LUO_console/console.png" width="640" alt="Debug console">

_Screenshots show the English version. The game's own pictures in them belong to Lizsoft and are not covered by the MIT license._

## 日本語

[画像](#pictures) · [ルイーゼの紹介（スキル15種の動画つき）](docs/louise.ja.md)

Steam 特別版（日本語 2.0002j、英語 2.0002e）と SotES Mod Loader 0.2.4 以降のための非公式ファンMODです。Windows 用のプレビュー版です。

1. **セーブをバックアップ。** ゲームを終了し、Steam の「管理 → ローカルファイルを閲覧」で `user` フォルダーを別の場所へコピーします。セーブは元のゲームと共用になります。
2. [SotES Mod Loader](https://github.com/Francesco149/sotes-mod-loader/releases/latest) を展開し、`sotes-launcher.exe` でローダーを入れます。
3. **Browse** の **Sources** に上のアドレスを貼り付け、**Add source** を押します。
4. 使いたいMODの **Install** を押し、ランチャーからゲームを起動します。

モンスター体力バーには MagicStoneHD も必要です（自動では入りません）。**ルイーゼが仲間になったセーブを、このMODなしで読み込んだり保存したりしないでください。**

## 中文

[图片](#pictures) · [鲁伊泽详细介绍（15 个技能动图）](docs/louise.zh-CN.md)

适用于 Steam 特别版（日文 2.0002j、英文 2.0002e）和 SotES Mod Loader 0.2.4 或更新版本的非官方同人 MOD，目前是测试版。这里不含游戏的中文翻译。

1. **先备份存档。** 退出游戏，在 Steam 里选「管理 → 浏览本地文件」，把 `user` 文件夹复制到别处。这样安装的 MOD 和原版共用存档。
2. 下载 [SotES Mod Loader](https://github.com/Francesco149/sotes-mod-loader/releases/latest)，解压后运行 `sotes-launcher.exe`，装好加载器。
3. 打开 **Browse**，展开 **Sources**，粘贴上面的网址，点 **Add source**。
4. 在想要的 MOD 旁点 **Install**，再从启动器开始游戏。

怪物血条需要同时安装 MagicStoneHD，启动器不会自动装。**鲁伊泽入过队的存档，不要在没装她的游戏里读取或保存。**

## Credits and license

Mods by LuoTianYi. Code is MIT; the game's material belongs to Lizsoft. Details: [NOTICE.md](NOTICE.md).
