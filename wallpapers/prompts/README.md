# Wallpaper prompts

One standalone prompt per wallpaper (`<name>.txt`), plus `_shared-style.md` with the common rules.
Prompts are engine-neutral and work in ChatGPT Image Generation (GPT Image) and Google Nano Banana 3.

| File | Output name | Mood | Used for |
|---|---|---|---|
| sunset-boulevard.txt | sunset-boulevard.png | warm sunset | daytime |
| midnight-vice.txt | midnight-vice.png | neon night | night |
| vice-minimal.txt | vice-minimal.png | abstract, focus | any |
| ocean-drive.txt | ocean-drive.png | art-deco blue hour | evening |
| purple-horizon.txt | purple-horizon.png | calm dusk landscape | any |

## Service settings
- **GPT Image (ChatGPT / API):** size `3840x2400` (multiple of 16, native 16:10), quality high, PNG.
  In the ChatGPT app ask for "landscape 16:10"; if it returns 16:9, that's fine — see below.
- **Nano Banana 3:** aspect ratio `16:9` (16:10 is not offered), resolution `4k` or `8k`, PNG.
  `scripts/wallpapers.sh prepare` centre-crops 16:9 to 16:10 (~5% trimmed from each side).

Save the raw downloads in `<checkout>/wallpapers/originals/` using the output names above,
then run `<checkout>/scripts/wallpapers.sh prepare && <checkout>/scripts/wallpapers.sh apply <name>`.
