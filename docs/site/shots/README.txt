The app's own screens, 780 x 1688, light and dark. One made-up person (Asha), partner Sam,
one day: Saturday 26 December 2026. Fictional data only. index.json says what each one shows.

They are made by docs/site/demo/shots_test.dart from the app's code, with the clock set to that
day, and stored here as NAME-light.webp and NAME-dark.webp.

  cut/      cut-outs with nothing behind them, at 3x: the tab bar with its lens in three places,
            cards, widgets, the ring, the pain map's figure. The glass in them is clear, so they
            need a quiet ground: light ones on the light wallpaper, dark ones on the dark.
  symbols/  twenty of the app's symbols (tool/symbols/svg) on their discs, with their colours in.

Then:  python3 docs/site/demo/pack_shots.py build/shots && python3 docs/site/encode_shots.py && python3 docs/site/build.py

Never use a picture that shows a partner "Luteal phase", private rows of the log, or a clock time.
