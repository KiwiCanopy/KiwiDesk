# Roadmap

What I'm planning for KiwiDesk next. It's a list, not a promise: the
order changes as I learn more, and now and then an idea turns out
not to be worth building. The
[milestones](https://github.com/KiwiCanopy/KiwiDesk/milestones) hold
the full picture, and the
[Discord](https://discord.gg/bYeTrJyZyS) is the place to talk about
any of it.

I'm building KiwiDesk to be the best window manager for macOS I can
imagine. It has come this far because people tried it and told me
what broke and what they missed. If you have an idea, I'd like to
hear it.

Where it is heading: today KiwiDesk assumes that each screen setup
wants its own configuration. That makes sense when setups have
different screen sizes and so call for different layouts or
workflows. Some people want the opposite: the same Spaces, splits and
settings at home, at the office and on the go, whatever screens they
plug in. The next releases move KiwiDesk towards that, one step at a
time.

<!--
KiwiDesk's "What's new" window shows the section below (#1813), so
it keeps a fixed shape: one "As of YYYY-MM-DD" line, then one-line
bullets (at most site/src/lib/roadmap.ts's MAX_ITEMS), written for
someone who has never seen the code, with no issue numbers. Leave
the section empty, heading only, to list nothing; never remove or
rename the heading. The site build refuses any other shape, and the
app hides a list older than NextOnMyList.maxAge. Everything outside
that section is free.
-->

## Next on my list

_As of 2026-12-19_

- KiwiHub as your app switcher: hold ⌘, press ⇥ to step through your apps, let go, and you're there
- Quit, hide or close from the list with ⌘Q, ⌘H and ⌘W, as in the macOS app switcher, but for single windows too
- Setup asks whether you'd like KiwiHub on ⌘⇥
