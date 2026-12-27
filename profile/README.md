[![Mega-DOS — a pixel-art PC at a neon sunset](./mega-dos.png)](https://mega-dos.dev/)

<p align="center">
  <a href="https://mega-dos.dev/docs/">Manual</a> ·
  <a href="https://mega-dos.dev/design/">Design</a> ·
  <a href="https://mega-dos.dev/blog/">Blog</a> ·
  <a href="https://mega-dos.dev/feeds/">Feeds</a>
</p>

**[Mega-DOS](https://mega-dos.dev/)** is an open-source operating system for 64-bit ARM and Intel UEFI computers. We’d like to be able to follow a file all the way from the moment we hit **Save** to the moment it’s safe to pull the plug. And if we don’t like what happens halfway down, we’d like to be able to change it.

Here’s [the test we’ve set ourselves](https://mega-dos.dev/design/specs/02/#p1--two-workloads-to-demonstrate). Give the machine **128 MiB of RAM**. Unplug the network cable. Rebuild the whole operating system from source, boot the result and take away the original tools. **Now do it again.**

## Make it say `HELLO`

We’re at [Stage 0](https://mega-dos.dev/docs/stage-0/). The [ARM64 guest](https://mega-dos.dev/docs/arm-checkpoint/) counts memory after UEFI exits and reports the result over the serial port. On x86‑64, you can already poke around in memory. [Boot the Q35 monitor in a disposable QEMU guest](https://mega-dos.dev/docs/quick-start/) and enter these lines at the `*`&nbsp;prompt. The command names are lowercase.

```text
create NOTE 4K
put NOTE 48454C4C4F
exam NOTE 0
```

There’s your `HELLO` on the right. See the `4C 4C` in the middle? That’s the `LL`. If you got stuck along the way, [tell us where](https://github.com/Mega-DOS/Website/issues), even if you figured it out. You only get to read the instructions for the first time once.

Where did the rest of your 128 MiB go? [Count the pages you get back from firmware](https://mega-dos.dev/docs/reclaimed-ram/). Then [follow the code from power-on to the prompt](https://github.com/Mega-DOS/Core/blob/main/docs/CONTEXT-MAP.md) or [help design the first self-hosting workstation](https://github.com/Mega-DOS/Design/issues/1).

<p align="center">
  <a href="https://mega-dos.dev/blog/but-why-tho/"><img width="360" src="https://mega-dos.dev/assets/cards/f18bde6a7f99ab51.png" alt="But why tho — why build a personal operating system?"></a>
  <a href="https://mega-dos.dev/blog/dos-mode/"><img width="360" src="https://mega-dos.dev/assets/cards/6122294eb57dc5b4.png" alt="This program cannot be run in DOS mode — inspecting our own boot image"></a>
</p>

*By Mega-DOS contributors and OpenAI Codex · [Artwork and credits](https://github.com/Mega-DOS/.github#artwork-and-credits)*
