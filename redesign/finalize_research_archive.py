from pathlib import Path
import json
root=Path(__file__).parent
folder=root/'references'/'my-calendar-emulator'
# The observed dialog, rather than the attempted destination, names this capture.
for ext in ['png','xml']:
    before=folder/f'91-pregnancy-home.{ext}'
    after=folder/f'91-pregnancy-payment-error.{ext}'
    if before.exists() and not after.exists():before.rename(after)
notes=folder/'RESEARCH_NOTES.md'
s=notes.read_text(encoding='utf-8')
pngs=len(list(folder.glob('*.png')))
xmls=len(list(folder.glob('*.xml')))
videos=list(folder.glob('*.mp4'))
s=s.replace('64 native PNG captures, 64 matching Android UI XML dumps, and six MP4 screen recordings',f'{pngs} native PNG captures, {xmls} matching Android UI XML dumps, and {len(videos)} saved MP4 screen recordings')
s=s.replace('The 64 captures are screen states',f'The {pngs} captures are screen states')
s=s.replace('Recording ended cleanly. All six recording files were pulled from the emulator. No `screenrecord` process remained at the end of the session.', 'Seven completed recording segments were saved. The final modes recording was not retrieved before the emulator became unavailable; it is not included or claimed as captured video.')
s=s.replace('The complete separate mood editor was **not** exhaustively scrolled in this bounded pass.', 'A follow-up pass captured the separate mood editor across captures 65–68 and mapped all 47 displayed labels into the redesigned catalogue.')
update='''

## Follow-up coverage and final archive audit

Captures 65–68 add the separate mood editor. Captures 69–77 add personal settings, PIN entry, theme, regional preferences, backup landing and the mode picker; no PIN was created and no backup was uploaded. Captures 78–90 record the pregnancy setup stages and reminder preferences reached in this session.

Capture `91-pregnancy-payment-error` is an unexpected **“Something went wrong / Your payment didn't go through”** app dialog after advancing pregnancy setup. It is not a pregnancy Home screenshot. No trial, purchase option or payment details were intentionally selected or supplied; billing was not retried. Capture 92 records the reachable state after the dialog. A completed pregnancy dashboard and perimenopause branch are not established by this archive.

`remaining-free-pages-05.mp4` is the seventh saved segment. The final `modes-06` device recording was not retrieved: the emulator was unavailable during archive finalization. Only nonempty local MP4s are indexed. The earlier bounded-pass limits above remain applicable where this follow-up does not explicitly extend coverage.
'''
if '## Follow-up coverage and final archive audit' not in s:s+=update
notes.write_text(s,encoding='utf-8')
print({'pngs':pngs,'xmls':xmls,'saved_recordings':len(videos)})
