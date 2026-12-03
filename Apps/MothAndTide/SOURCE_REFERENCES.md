# Source references for Siltmoth’s Lantern Atlas

> Imported into this repository from the original MothAndTide project on 2026-12-03. Only the iOS wrapper, the bundled `Web` game and the font licences were imported; links marked "original project only" refer to files that were not imported. The archives below were inspected in a local source collection and are not part of this repository.

| Archive | Files inspected | Finding |
| --- | --- | --- |
| `Unity2D-BoxMan-master.zip` | `Unity2D-BoxMan-master/Assets/Scripts/Player.cs`, `GameManager.cs` | One-cell input, advance validation, and objective checks. Unity 5.6.4f1. No project license found in the archive. Architecture reference. |
| `chinese-chess-unity-master.zip` | `chinese-chess-unity-master/Assets/Scripts/core/Game.cs`, `Position.cs` | Separates grid coordinates and turn resolution from presentation. Unity 2019.3.14f1. No project license found in the archive. Architecture reference. |
| `maze-runner.zip` | `maze-runner-master/Assets/Scripts/MazeBuilder.cs` | Keeps candidate gateway connections and resolves geometry overlap during maze assembly. Unity 2019.3.7f1. No project license found in the archive. Architecture reference. |
| `UnityTetris-master.zip` | `UnityTetris-master/Assets/Scripts/Engine/Playfield.cs`, `UnityTetris-master/LICENSE` | Includes the rectangular coordinate bounds check. Adapted for each harbor’s dimensions as `Harbor.InBounds`, called by `TideRules.Advance`. Project MIT, copyright 2018 Murillo Pugliesi Lopes. |
| `Sycophant-master.zip` | `Sycophant-master/Assets/Source/Helpers/ExtensionMethods.cs`, `Assets/Source/Core/Input/Helpers/UIButtonPress.cs`, `Sycophant-master/LICENSE` | Adapted the scalar `Towards` helper as `HarborGame.StepTowards` for newly lit lantern feedback. Reviewed the old touch component. Project MIT, copyright 2017 Adam Anderson, David Pokora, and Hellen TsimOgiannh. |

The Unity build includes the full UnityTetris MIT license (`Unity/Assets/Resources/Legal/UnityTetris-MIT.txt`, original project only) and Sycophant MIT license (`Unity/Assets/Resources/Legal/Sycophant-MIT.txt`, original project only) as Resources text assets. The echo replay, circuit rules, simultaneous seal and lantern timing, tide gates, echo anchor bridges, tide bells, the gaze mechanic, echo-retrieved dead letters, harbor layouts and UI were authored for Siltmoth’s Lantern Atlas. The courier portrait, harbor panoramas, lantern detail, board tokens, gaze eye, aged paper, and worn ink were modeled and rendered in Blender for this game.

Original soundtrack cues and gameplay sound effects were composed and synthesized for this game. See audio source and masters (`Audio`, original project only).

## 已实装美术与字体

`Art/Integrated` (fonts licences in [Art/Integrated/Fonts](Art/Integrated/Fonts); images bundled in [Web/Art](Web/Art)) 打包本作批准的冷蓝夜港和紫黑潮界、人物和环境概念图、五件 Blender 道具、蚀刻港景、应用图标以及分镜。夜港原图来自 C 港景审稿 (`ArtReview/01/C-Harbor-World.png`, original project only)；打包时分离两幅画，裁切包内区域的 RGB 像素保持一致。资源出处和裁切参数见 Tools/prepare-art.mjs (`Tools/prepare-art.mjs`, original project only)。

中文关名和标题使用 Noto Serif SC，英文使用 IM Fell English SC；游戏读数与字幕继续使用清楚的正文形。两套本地字形的 [SIL 许可](Art/Integrated/Fonts) 随 Web / iOS 资源附带。

## Generated assets (import note)

Recorded from the original project's own notes when it was imported; not independently re-verified.

- Harbor panoramas (`Web/Art/harbor_night.png`, `harbor_other.png`), the etched harbor, character and cast boards, the environment plate, the portrait header and the app icon derive from concept art that the original project records as made with an unnamed built-in image generator ("内置 ImageGen"). The generator and its terms are not recorded.
- The English cutscene voice track (`Web/dub-data.js`) was generated locally with `mlx-community/Qwen3-TTS-12Hz-1.7B-VoiceDesign-6bit` (model card licence: Apache-2.0) from text voice descriptions, without any real-person voice reference.
- Music and sound effects (`Web/harbor_score.m4a`, `Web/uncounted_score.m4a`, `Web/cue-bank.js`) were synthesized procedurally with NumPy scripts; no sample libraries are referenced.
- Props, board tokens, paper and ink textures were rendered from Blender scenes made for this game.
