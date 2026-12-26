[![Mega-DOS — a pixel-art PC at a neon sunset](./mega-dos.png)](https://mega-dos.dev/)

<p align="center">
  <a href="https://mega-dos.dev/"><strong>mega-dos.dev</strong></a> ·
  <a href="https://mega-dos.dev/docs/">Manual</a> ·
  <a href="https://mega-dos.dev/design/">Design</a> ·
  <a href="https://mega-dos.dev/blog/">Blog</a> ·
  <a href="https://mega-dos.dev/feeds/">Feeds</a>
</p>

**Mega-DOS** is an open-source operating system for 64-bit ARM and Intel UEFI computers. We’d like to be able to follow a file all the way from the moment we hit **Save** to the moment it’s safe to pull the plug. And if we don’t like what happens halfway down, we’d like to be able to change it.

Here’s [the test we’ve set ourselves](https://mega-dos.dev/design/specs/02/#p1--two-workloads-to-demonstrate). Give the machine **128 MiB of RAM**. Unplug the network cable. Rebuild the whole operating system from source, boot the result and take away the original tools. **Now do it again.**

## Make it say `HELLO`

We’re at [Stage 0](https://mega-dos.dev/docs/stage-0/). The monitor runs on an emulated x86-64 PC. Our [first ARM64 milestone](https://mega-dos.dev/design/specs/13/#two-uefi-demonstrations) is a message on the serial port. To try it today, [boot the x86-64 monitor in QEMU](https://mega-dos.dev/docs/quick-start/) and enter these lines at the `*` prompt.

```text
CREATE NOTE 4K
PUT NOTE 48454C4C4F
EXAM NOTE 0
```

There’s your `HELLO` on the right. The two `4C`s are the two `L`s. If you got stuck along the way, [tell us where](https://github.com/Mega-DOS/mega-dos.github.io/issues), even if you figured it out. You only get to read the instructions for the first time once.

Want to dig deeper? [Follow the code from power-on to the prompt](https://github.com/Mega-DOS/MD-Core/blob/main/CONTEXT-MAP.md) or [help design the first self-hosting workstation](https://github.com/Mega-DOS/MD-Design/issues/1).

<p align="center">
  <a href="https://mega-dos.dev/blog/but-why-tho/"><img width="49%" src="https://mega-dos.dev/assets/cards/f18bde6a7f99ab51.png" alt="But why tho — why build a personal operating system?"></a>
  <a href="https://mega-dos.dev/blog/dos-mode/"><img width="49%" src="https://mega-dos.dev/assets/cards/6122294eb57dc5b4.png" alt="This program cannot be run in DOS mode — inspecting our own boot image"></a>
</p>

*By Mega-DOS contributors and OpenAI Codex · [Artwork and credits](https://github.com/Mega-DOS/.github#artwork-and-credits)*
