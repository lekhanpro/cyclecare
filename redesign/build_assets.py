from pathlib import Path
import json, re, shutil
from xml.sax.saxutils import escape

ROOT = Path(__file__).parent
A = ROOT/'assets'
(A/'pets').mkdir(parents=True,exist_ok=True)
(A/'icons').mkdir(exist_ok=True)
generated = Path('C:/Users/lekhan hr/.codex/generated_images/01a18d17-27c0-7882-bdf7-5804f68d14f8')
pet_files = {'luna-bunny':'exec-5282fd98-ff10-4225-9478-b23b8ba3b932.png','miso-cat':'exec-dd0aaf4c-69fb-4550-ba23-c58d3d11b721.png','maple-bear':'exec-87f0d06a-ca7f-4efc-b1c6-d24b8f16eb12.png','pip-fox':'exec-7f718d19-1fbd-4a06-9548-7b7f1cf41dae.png'}
for name,file in pet_files.items():
    shutil.copyfile(generated/file,A/'pets'/f'{name}.png')

# Original rounded 24px vector family. Aliases retain the app's exact semantic API.
P = {
'drop':'<path d="M12 3C10 6 5.5 10.7 5.5 15a6.5 6.5 0 0 0 13 0C18.5 10.7 14 6 12 3Z"/><path d="M9 15a3 3 0 0 0 3 3"/>',
'spot':'<circle cx="8" cy="9" r="1.3"/><circle cx="16" cy="8" r="1.3"/><circle cx="12" cy="15" r="1.3"/><circle cx="6" cy="17" r="1"/><circle cx="19" cy="16" r="1"/>',
'cycle':'<path d="M19.5 9a8 8 0 0 0-14-2M4.5 15a8 8 0 0 0 14 2"/><path d="M5 3v5h5M19 21v-5h-5"/>',
'calendar':'<rect x="4" y="5" width="16" height="16" rx="4"/><path d="M4 10h16M8 3v4M16 3v4M8 14h.01M12 14h.01M16 14h.01M8 17h.01M12 17h.01"/>',
'leaf':'<path d="M20 4C9 3 3 8 5 14s15 7 15-10Z"/><path d="M4 21 16 9M9 15v-5M9 15h5"/>',
'sun':'<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.4 1.4M17.6 17.6 19 19M5 19l1.4-1.4M17.6 6.4 19 5"/>',
'moon':'<path d="M20.5 14A9 9 0 0 1 10 3.5 9 9 0 1 0 20.5 14Z"/><path d="m17 3 .5 1.5L19 5l-1.5.5L17 7l-.5-1.5L15 5l1.5-.5Z"/>',
'thermometer':'<path d="M9 5a3 3 0 0 1 6 0v9a5 5 0 1 1-6 0V5Z"/><path d="M12 8v9M17 6h3M17 10h2"/><circle cx="12" cy="18" r="1"/>',
'note':'<path d="M20 12v6a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3h6"/><path d="m10 14 1-4 7-7a2 2 0 0 1 3 3l-7 7-4 1ZM16 5l3 3M7 17h7"/>',
'plus':'<path d="M12 5v14M5 12h14"/>',
'pain':'<path d="m5 5 14 14M5 19 19 5"/><rect x="2.5" y="8" width="19" height="8" rx="3" transform="rotate(-45 12 12)"/><path d="M10 10h.01M14 14h.01M12 12h.01"/>',
'bolt':'<path d="m13 2-9 12h7l-1 8 10-13h-7l1-7Z"/>',
'head':'<path d="M9 21v-4a7 7 0 1 1 10-7l2 4h-3v4h-4v3"/><path d="m10 6-2 4h4l-2 4"/>',
'bloating':'<path d="M9 3 8 8c-5 4-5 11 0 13M15 3l1 5c5 4 5 11 0 13M7 13h10M7 17h10"/><path d="m5 11 2 2-2 2M19 15l-2 2 2 2"/>',
'water':'<path d="m5 4 2 17h10l2-17H5ZM6 10c4-3 8 3 12 0"/>',
'food':'<path d="M5 3v6a3 3 0 0 0 6 0V3M8 3v18M18 21V3c-5 3-5 9 0 9"/>',
'weight':'<rect x="3" y="4" width="18" height="17" rx="4"/><path d="M8 8a6 6 0 0 1 8 0l-2 4h-4L8 8ZM12 9l1-2"/>',
'exercise':'<path d="M3 8v8M6 5v14M6 12h12M18 5v14M21 8v8"/>',
'pill':'<rect x="3" y="7" width="18" height="10" rx="5" transform="rotate(-45 12 12)"/><path d="m8.5 8.5 7 7"/>',
'patch':'<rect x="4" y="4" width="16" height="16" rx="5"/><path d="M9 9h6v6H9zM7 7h.01M17 7h.01M7 17h.01M17 17h.01"/>',
'ring':'<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="5"/>',
'iud':'<path d="M5 7c0-4 14-4 14 0M12 5v13c0 3 4 3 4 0M9 9h6M9 12h6M9 15h6"/>',
'implant':'<path d="m7 4 10 16M10 3l10 16"/>',
'injection':'<path d="m14 3 7 7M16 5l-4 4M19 8l-4 4M11 8l5 5-6 6-5-5 6-6ZM5 19l-3 3M6 15l3 3"/>',
'shield':'<path d="m12 3 8 3v6c0 5-8 9-8 9s-8-4-8-9V6l8-3Z"/><path d="m8 12 3 3 5-6"/>',
'grid':'<rect x="3" y="3" width="7" height="7" rx="2"/><rect x="14" y="3" width="7" height="7" rx="2"/><rect x="3" y="14" width="7" height="7" rx="2"/><rect x="14" y="14" width="7" height="7" rx="2"/>',
'minus':'<path d="M5 12h14"/><circle cx="12" cy="12" r="9"/>',
'flower':'<path d="M12 10C4-3-1 11 9 12c-13 1-5 14 3 3 7 11 16-2 3-3 10-1 5-15-3-2Z"/><circle cx="12" cy="12" r="2"/>',
'pulse':'<path d="M3 12h4l3-7 4 14 3-7h4"/>',
'book':'<path d="M12 5C8 2 4 3 2 4v15c3-2 7-1 10 1 3-2 7-3 10-1V4c-2-1-6-2-10 1ZM12 5v15M5 7l4 1M5 11l4 1M15 8l4-1M15 12l4-1"/>',
'flask':'<path d="M9 3h6M10 3v7L4 19a1.4 1.4 0 0 0 1.2 2h13.6a1.4 1.4 0 0 0 1.2-2l-6-9V3M7 15h10"/><circle cx="12" cy="18" r=".5"/>',
'microscope':'<path d="m9 3 5 2-3 8-5-2 3-8ZM5 18a8 8 0 0 0 14-6M3 22h18M12 21v-3M5 15h7"/>',
'document':'<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9l-6-6ZM14 3v6h6M8 13h8M8 17h5"/>',
'medical':'<rect x="3" y="6" width="18" height="15" rx="4"/><path d="M8 6V3h8v3M12 10v7M8.5 13.5h7"/>',
'pregnancy':'<circle cx="10" cy="4" r="2"/><path d="M10 8c8 0 11 9 3 9h-1l-1 5M8 8l-2 6 3 2-1 6M9 10l3 4h4"/>',
'baby':'<path d="M5 9a8 8 0 0 1 14 0c5-1 5 6 1 5a8 8 0 0 1-16 0c-4 1-4-6 1-5Z"/><path d="M12 3c4 3-2 6-2 2M9 11h.01M15 11h.01M9 15q3 3 6 0"/>',
'bunny':'<path d="M8 10C1-4 10-1 10 9M14 9c0-10 9-13 2 1"/><path d="M8 9c-8 4-4 13 4 12 8 1 12-8 4-12"/><path d="M9 14h.01M15 14h.01M10 17q2 3 4 0"/>',
'cat':'<path d="M4 11V3l6 4h4l6-4v8c4 13-20 13-16 0Z"/><path d="M8 12h.01M16 12h.01M10 16q2 2 4 0M3 14l4 1M17 15l4-1"/>',
'bear':'<circle cx="5" cy="6" r="3"/><circle cx="19" cy="6" r="3"/><ellipse cx="12" cy="13" rx="9" ry="8"/><path d="M8 11h.01M16 11h.01"/><ellipse cx="12" cy="15" rx="3" ry="2.5"/><path d="M11 14h2"/>',
'fox':'<path d="M4 11 3 3l7 4h4l7-4-1 8 1 4-9 7-9-7 1-4Z"/><path d="m4 11 8 8 8-8M8 11h.01M16 11h.01M11 17h2"/>',
'flame':'<path d="M13 2c2 7 9 9 7 15-2 7-15 6-16 0-1-5 3-8 4-10 0 4 2 5 3 4 2-2 2-5 2-9Z"/><path d="M12 14c-5 6 6 8 0 0Z"/>',
'trophy':'<path d="M7 3h10v8a5 5 0 0 1-10 0V3ZM7 5H3v3a5 5 0 0 0 5 5M17 5h4v3a5 5 0 0 1-5 5M12 16v5M7 21h10"/>',
'lock':'<rect x="5" y="10" width="14" height="12" rx="4"/><path d="M8 10V6a4 4 0 0 1 8 0v4M12 15v3"/>',
'star':'<path d="m12 3 2.8 5.7 6.2.9-4.5 4.4 1.1 6.2-5.6-3-5.6 3 1.1-6.2L3 9.6l6.2-.9L12 3Z"/>',
'sparkle':'<path d="m11 3 2.2 6.8L20 12l-6.8 2.2L11 21l-2.2-6.8L2 12l6.8-2.2L11 3ZM19 2v5M16.5 4.5h5"/>',
'heart':'<path d="M12 21C9 18 2 14 2 8a5 5 0 0 1 10-1 5 5 0 0 1 10 1c0 6-7 10-10 13Z"/>',
'target':'<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1"/>',
'home':'<path d="m3 10 9-7 9 7M5 9v11a1 1 0 0 0 1 1h4v-7h4v7h4a1 1 0 0 0 1-1V9"/>',
'chart':'<path d="M4 3v18h17M8 16v-5M13 16V6M18 16V9"/>',
'settings':'<path d="m9 3 1 3h4l1-3 4 3-1 3 2 3 3 1-2 4-3-1-3 2-1 3h-4l-1-3-3-2-3 1-2-4 3-1 2-3-1-3 4-3Z"/><circle cx="12" cy="12" r="3"/>',
'bell':'<path d="M5 17c3-3 1-10 4-12a5 5 0 0 1 6 0c3 2 1 9 4 12H5ZM9 20a3 3 0 0 0 6 0M12 2v2"/>',
'people':'<circle cx="8" cy="7" r="3"/><circle cx="17" cy="9" r="2.5"/><path d="M2 21v-3a6 6 0 0 1 12 0v3M16 15a5 5 0 0 1 6 5v1"/>',
'help':'<circle cx="12" cy="12" r="9"/><path d="M9 9a3 3 0 1 1 5 2c-2 1-2 1-2 3M12 17h.01"/>',
'blocked':'<circle cx="12" cy="12" r="9"/><path d="m6 6 12 12"/>',
'check':'<path d="m5 12 4 4L19 6"/>',
'compass':'<circle cx="12" cy="12" r="9"/><path d="m16 8-2 6-6 2 2-6 6-2Z"/>',
'chat':'<path d="M21 11a9 9 0 0 1-9 9H8l-6 2 2-6v-4a9 9 0 0 1 17-1Z"/><path d="M8 10h8M8 14h5"/>',
'back':'<path d="m14 5-7 7 7 7"/>',
'forward':'<path d="m10 5 7 7-7 7"/>',
'up':'<path d="m5 15 7-7 7 7"/>',
'down':'<path d="m5 9 7 7 7-7"/>',
'close':'<path d="m6 6 12 12M6 18 18 6"/>',
'search':'<circle cx="10" cy="10" r="6"/><path d="m15 15 6 6"/>',
'share':'<circle cx="18" cy="4" r="3"/><circle cx="5" cy="12" r="3"/><circle cx="18" cy="20" r="3"/><path d="m8 11 7-5M8 14l7 4"/>',
'copy':'<rect x="8" y="8" width="13" height="13" rx="3"/><path d="M16 8V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v9a2 2 0 0 0 2 2h3"/>',
'trash':'<path d="M3 6h18M8 6V3h8v3M5 6l1 15h12l1-15M10 10v7M14 10v7"/>',
'eye':'<path d="M2 12C7 2 17 2 22 12 17 22 7 22 2 12Z"/><circle cx="12" cy="12" r="3"/>',
'download':'<path d="M12 3v12m-5-5 5 5 5-5M4 16v5h16v-5"/>',
'upload':'<path d="M12 16V4m-5 5 5-5 5 5M4 17v4h16v-4"/>',
'undo':'<path d="M4 10h10a6 6 0 0 1 0 12M4 10l5-5M4 10l5 5"/>',
'filter':'<path d="M3 6h18M6 12h12M9 18h6"/><circle cx="8" cy="6" r="2"/><circle cx="16" cy="12" r="2"/>',
'clock':'<circle cx="12" cy="12" r="9"/><path d="M12 6v6l4 2"/>',
'bookmark':'<path d="M5 3h14v19l-7-4-7 4V3Z"/>',
'fingerprint':'<path d="M4 9C4 0 20 0 20 9M7 19c2-5-3-12 5-12s3 12 6 14M4 13v5M10 22c3-5-2-12 2-12s-1 8 3 12"/>',
'palette':'<path d="M12 3C0 3 0 21 11 21c4 0-1-6 4-5 9 2 9-13-3-13Z"/><circle cx="7" cy="9" r=".7"/><circle cx="12" cy="7" r=".7"/><circle cx="17" cy="9" r=".7"/>',
'paw':'<ellipse cx="12" cy="16" rx="6" ry="5"/><ellipse cx="5" cy="8" rx="2" ry="3"/><ellipse cx="10" cy="5" rx="2" ry="3"/><ellipse cx="16" cy="6" rx="2" ry="3"/><ellipse cx="20" cy="11" rx="2" ry="3"/>',
}
for mood,mouth,extra in [
('happy','M7 13q5 7 10 0',''),('calm','M8 15q4 3 8 0',''),('neutral','M8 15h8',''),
('focused','M8 15h8','<path d="m6 7 4 1M14 8l4-1"/>'),('irritable','M8 17q4-4 8 0','<path d="m6 7 4 2M14 9l4-2"/>'),
('sad','M8 17q4-5 8 0',''),('anxious','M8 16q2-3 4 0t4 0','<path d="M18 4c3 3 1 5-1 3"/>'),
('energetic','M7 13q5 7 10 0','<path d="m19 1 1 3 3 1-3 1-1 3"/>'),('sleepy','M8 16q4 2 8 0','<path d="M17 1h4l-4 4h4"/>'),('excited','M7 13q5 9 10 0Z','')]:
    eyes = '<path d="M7 10h.01M17 10h.01"/>' if mood!='sleepy' else '<path d="M6 10q2 2 4 0M14 10q2 2 4 0"/>'
    P['mood-'+mood]=f'<circle cx="12" cy="12" r="9"/>{eyes}<path d="{mouth}"/>{extra}'

P.update({
'circle':'<circle cx="12" cy="12" r="8"/>',
'arrowForward':'<path d="M3 12h18m-7-7 7 7-7 7"/>',
'arrowUp':'<path d="M12 21V3m-7 7 7-7 7 7"/>',
'external':'<path d="M13 3h8v8M21 3 10 14M9 4H5a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2h13a2 2 0 0 0 2-2v-4"/>',
'cloudOff':'<path d="M8 7a7 7 0 0 1 12 5c5 2 3 7-1 7h-3M7 19H5a4 4 0 0 1-2-7M3 3l18 18"/>',
'compare':'<path d="M3 7h16m-4-4 4 4-4 4M21 17H5m4-4-4 4 4 4"/>',
'cookie':'<path d="M21 12c-6 0-8-3-8-9a9 9 0 1 0 8 9Z"/><circle cx="8" cy="10" r=".7"/><circle cx="12" cy="16" r=".7"/><circle cx="6" cy="16" r=".7"/>',
'egg':'<path d="M19 14c0 9-14 9-14 0 0-4 4-12 7-12s7 8 7 12Z"/><path d="M8 15q0 4 4 4"/>',
'warning':'<path d="m12 3 10 18H2L12 3ZM12 9v5M12 17h.01"/>',
'calendarOff':'<rect x="4" y="5" width="16" height="16" rx="4"/><path d="M4 10h16M8 3v4M16 3v4M9 14l6 4M9 18l6-4"/>',
'filterOff':'<path d="M3 5h18l-7 8v7l-4-2v-5L3 5ZM3 3l18 18"/>',
'face':'<path d="M5 7C5 1 19 1 19 7v5c0 13-14 13-14 0V7ZM5 8c3 0 7-2 8-5 0 4 3 5 6 5M9 12h.01M15 12h.01M10 16q2 2 4 0"/>',
'flag':'<path d="M5 22V3c4-3 9 3 14 0v10c-5 3-10-3-14 0"/>',
'quote':'<path d="M3 6h7v7c0 5-2 6-6 6v-3c2 0 3-1 3-3H3V6ZM14 6h7v7c0 5-2 6-6 6v-3c2 0 3-1 3-3h-4V6Z"/>',
'gavel':'<path d="m13 3 8 8-4 4-8-8 4-4ZM11 11 3 19M9 4l11 11M2 22h13"/>',
'hourglass':'<path d="M6 3h12M6 21h12M7 3v4l10 10v4M17 3v4L7 17v4M9 18h6"/>',
'hub':'<circle cx="12" cy="12" r="3"/><circle cx="4" cy="4" r="2"/><circle cx="20" cy="4" r="2"/><circle cx="12" cy="21" r="2"/><path d="m6 6 4 4M18 6l-4 4M12 15v4"/>',
'info':'<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7h.01"/>',
'box':'<path d="m3 7 9-4 9 4v13H3V7ZM3 7h18M9 11h6"/>',
'key':'<circle cx="7" cy="8" r="5"/><path d="m11 12 10 10M15 16l3-3M18 19l3-3"/>',
'tag':'<path d="M3 3h9l10 10-9 9L3 12V3Z"/><circle cx="8" cy="8" r="1"/>',
'bulb':'<path d="M8 17c0-3-4-4-4-8a8 8 0 0 1 16 0c0 4-4 5-4 8H8ZM9 20h6M10 23h4M12 17v-5l-3-3M12 12l3-3"/>',
'linkOff':'<path d="m3 3 18 18M8 16l-2 2a4 4 0 0 1-6-6l3-3a4 4 0 0 1 6 0M16 8l2-2a4 4 0 0 1 6 6l-3 3a4 4 0 0 1-6 0"/>',
'list':'<path d="M9 6h12M9 12h12M9 18h12M3 6h.01M3 12h.01M3 18h.01"/>',
'unlock':'<rect x="5" y="10" width="14" height="12" rx="4"/><path d="M8 10V6a4 4 0 0 1 8 0M12 15v3"/>',
'logout':'<path d="M10 3H4v18h6M8 12h14m-5-5 5 5-5 5"/>',
'mail':'<rect x="2" y="4" width="20" height="16" rx="4"/><path d="m3 6 9 7 9-7"/>',
'person':'<circle cx="12" cy="7" r="4"/><path d="M4 22v-3a8 8 0 0 1 16 0v3"/>',
'pdf':'<path d="M14 3H5v18h14V8l-5-5ZM14 3v5h5M7 16h3M10 13c0 5-3 6-3 3 0-2 8 1 8-1"/>',
'pin':'<path d="M8 3h8l-1 6 4 4H5l4-4-1-6ZM12 13v9"/>',
'qr':'<path d="M3 3h6v6H3zM15 3h6v6h-6zM3 15h6v6H3zM15 15h3v3h3v3h-6v-6ZM18 12h3M12 3v6M12 12v3M3 12h6M12 18v3"/>',
'school':'<path d="m2 8 10-5 10 5-10 5L2 8ZM6 10v7c4 3 8 3 12 0v-7M22 8v9"/>',
'sick':'<circle cx="12" cy="12" r="9"/><path d="M8 9h.01M16 9h.01M8 16q4-4 8 0M14 14l5 5M17 17l2-2"/>',
'gauge':'<path d="M4 20a10 10 0 1 1 16 0H4ZM12 15l5-6M6 12H4M8 6 7 5M16 6l1-1M20 12h-2"/>',
'ruler':'<rect x="2" y="7" width="20" height="10" rx="2"/><path d="M6 7v4M10 7v6M14 7v4M18 7v6"/>',
'sliders':'<path d="M3 6h18M3 12h18M3 18h18"/><circle cx="8" cy="6" r="2" fill="var(--paper,#fffdfa)"/><circle cx="16" cy="12" r="2" fill="var(--paper,#fffdfa)"/><circle cx="9" cy="18" r="2" fill="var(--paper,#fffdfa)"/>',
'vibrate':'<rect x="8" y="3" width="8" height="18" rx="2"/><path d="m4 6-2 3 2 3-2 3 2 3M20 6l2 3-2 3 2 3-2 3M11 18h2"/>',
'eyeOff':'<path d="M3 3l18 18M9 5c5-1 10 2 13 7-1 2-2 3-4 4M6 6c-2 2-3 4-4 6 5 8 12 8 15 5M10 10a3 3 0 0 0 4 4"/>',
'waves':'<path d="M2 7q3-4 6 0t6 0 6 0M2 12q3-4 6 0t6 0 6 0M2 17q3-4 6 0t6 0 6 0"/>',
'medal':'<circle cx="12" cy="9" r="6"/><path d="m8 14-3 8 7-3 7 3-3-8M12 6v6M9 9h6"/>',
'battery':'<rect x="3" y="6" width="17" height="12" rx="3"/><path d="M22 10v4M7 10v4M11 10v4"/>',
'moonOff':'<path d="M20 15A9 9 0 0 1 10 4M6 6a9 9 0 0 0 12 12M3 3l18 18"/>',
'bellOff':'<path d="M9 4c6-3 9 2 8 9M7 7c-1 4 0 7-3 10h14M9 20q3 3 6 0M3 3l18 18"/>',
'bellPause':'<path d="M5 17c3-3 1-10 4-12a5 5 0 0 1 6 0c3 2 1 9 4 12H5ZM9 20q3 3 6 0M10 9v4M14 9v4"/>',
'bloodTest':'<path d="M5 3h7M6 3v15a3 3 0 0 0 6 0V3M6 10h6M18 6c-5 6-5 8 0 9 5-1 5-3 0-9Z"/>',
'acne':'<path d="M5 7C5 1 19 1 19 7v5c0 13-14 13-14 0V7ZM9 10h.01M15 10h.01M10 16q2 2 4 0"/><circle cx="7.5" cy="13" r=".7"/><circle cx="16.5" cy="14" r=".7"/><circle cx="9" cy="18" r=".7"/>',
'backPain':'<path d="M8 3q-5 7 0 12l-2 6M16 3q5 7 0 12l2 6M12 3v18M10 7h4M10 11h4M10 15h4"/>',
'nausea':'<circle cx="12" cy="12" r="9"/><path d="m6 8 3 2-3 2M18 8l-3 2 3 2M7 16q2-3 5 0t5 0"/>',
'breast':'<path d="M8 3v4C0 9 1 20 7 20c4 0 5-4 5-8 0 4 1 8 5 8 6 0 7-11-1-13V3M12 4v8M6 15h.01M18 15h.01"/>',
'dizzy':'<circle cx="12" cy="12" r="9"/><path d="m6 8 4 4M6 12l4-4M14 8l4 4M14 12l4-4M9 17q3-3 6 0M5 3c5-3 14 0 14 2"/>',
'digestion':'<path d="M10 3v6c-8-3-10 10-3 12h8c10-2 7-17 0-12V3M9 13c-5-1-5 5 0 4h5c5 0 4-5 0-4h-2M9 17v4"/>',
'hotFlash':'<path d="M8 21V11a4 4 0 0 1 8 0v10M10 4l1-2M16 5l2-2M20 9l2-1M4 5l2 2M5 12l-3-1M8 21h8"/><path d="M12 13v5m-2-2 2 2 2-2"/>',
'nightSweat':'<path d="M16 4A8 8 0 1 0 20 17M17 8c-6 7-4 10 0 10s6-3 0-10ZM5 4l1-2M3 8H1"/>',
'pelvis':'<path d="M6 3 4 10c-2 9 3 13 8 9 5 4 10 0 8-9l-2-7M4 10l8 4 8-4M12 14v5M7 7h10"/>',
'insomnia':'<path d="M3 18V9M3 14h18v7M3 18h18M5 14v-4h5v4M15 9l4-4M15 5l4 4M3 21v-3"/>',
'condom':'<rect x="3" y="3" width="18" height="18" rx="3"/><circle cx="12" cy="12" r="5"/><path d="M3 7h2M19 7h2M3 17h2M19 17h2"/>',
})

names = re.findall(r'static const IconData (\w+) =',Path('D:/cyclecare/lib/core/theme/app_icons.dart').read_text())
groups = {
'drop':['flow','period','discharge'], 'spot':['spotting'], 'cycle':['cycle'], 'calendar':['calendar','calendarRange','appointment'],
'leaf':['fertile','goalConceive'], 'sun':['ovulation'], 'moon':['luteal','pms','sleep','goalPerimenopause'], 'thermometer':['temperature','naturalFamily'],
'note':['notes'], 'plus':['log'], 'pain':['pain','patch'], 'bolt':['cramps','energy'], 'head':['headache'], 'bloating':['bloating'],
'water':['water'], 'food':['nutrition','feed'], 'weight':['weight'], 'exercise':['exercise'], 'pill':['medicine','pill','progestinPill'],
'ring':['ring'], 'iud':['iud','copperIud'], 'implant':['implant'], 'injection':['injection'], 'shield':['shield'], 'condom':['condom'],
'grid':['methodOther'], 'minus':['methodNone'], 'flower':['basics','wellbeing'], 'pulse':['symptoms'], 'medical':['conditions','clinician'],
'book':['article','library','weekByWeek'], 'flask':['science'], 'microscope':['microscope'], 'document':['document'],
'pregnancy':['pregnancy','goalPregnancy'], 'baby':['kicks'], 'bunny':['petBunny'], 'cat':['petCat'], 'bear':['petBear'], 'fox':['petFox'],
'flame':['streak'], 'trophy':['trophy'], 'lock':['locked','privacy'], 'star':['star'], 'sparkle':['sparkle','ai'],
'heart':['cuddle','partner','goalWellness'], 'target':['goalTrack'], 'home':['home'], 'chart':['insights','chart'], 'settings':['settings'],
'bell':['reminders'], 'people':['partnerPair'], 'help':['help'], 'blocked':['blocked'], 'check':['success'], 'compass':['compass'], 'chat':['chat'],
}
mapping={n:k for k,ns in groups.items() for n in ns}
for n in names:
    if n.startswith('mood'): mapping[n]='mood-'+n[4:].lower()
extras=['back','forward','up','down','close','search','share','copy','trash','eye','download','upload','undo','filter','clock','bookmark','fingerprint','palette','paw','check','plus']
extras += ['circle','arrowForward','arrowUp','external','cloudOff','compare','cookie','egg','warning','calendarOff','filterOff','face','flag','quote','gavel','hourglass','hub','info','box','key','tag','bulb','linkOff','list','unlock','logout','mail','person','pdf','pin','qr','school','sick','gauge','ruler','sliders','vibrate','eyeOff','waves','medal','battery','moonOff','bellOff','bellPause','bloodTest','acne','backPain','nausea','breast','dizzy','digestion','hotFlash','nightSweat','pelvis','insomnia']
for n in extras:
    if n not in names: names.append(n)
    mapping[n]=n
manifest=[]
symbols=[]
for n in names:
    key=mapping[n]
    body=P[key]
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" role="img"><title>{escape(n)}</title>{body}</svg>'
    (A/'icons'/f'{n}.svg').write_text(svg,encoding='utf8')
    symbols.append(f'<symbol id="{n}" viewBox="0 0 24 24">{body}</symbol>')
    manifest.append({'name':n,'shape':key,'file':f'assets/icons/{n}.svg','semantic_alias':n!=key,'grid':24,'stroke':1.7})
(A/'icons'/'sprite.svg').write_text('<svg xmlns="http://www.w3.org/2000/svg">'+''.join(symbols)+'</svg>',encoding='utf8')
(A/'icons'/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
(A/'icon-data.json').write_text(json.dumps({n:P[mapping[n]] for n in names}),encoding='utf8')
# Every pre-existing Material/Cupertino glyph is accounted for in this migration map.
registry=Path('D:/cyclecare/lib/core/theme/app_icons.dart').read_text()
material_map={glyph:name for name,glyph in re.findall(r'static const IconData (\w+) = Icons\.([a-z0-9_]+)',registry)}
direct={
'accessibility_new':'wellbeing','add_alert':'reminders','add_circle_outline':'plus','add':'plus','arrow_forward':'arrowForward','arrow_upward':'arrowUp',
'battery_2_bar':'battery','bedtime_off':'moonOff','bloodtype':'bloodTest','blur_circular':'spotting','bookmark_add':'bookmark','bookmark_border':'bookmark','bookmark_remove':'bookmark','bookmark':'bookmark',
'calendar_month':'calendar','calendar_today':'calendar','calendar_view_month':'calendar','calendar_view_week':'calendarRange','cancel':'close','check':'check','chevron_left':'back','chevron_right':'forward','circle':'circle','close':'close',
'cloud_off':'cloudOff','compare_arrows':'compare','content_paste':'copy','cookie':'cookie','copy':'copy','delete_forever':'trash','delete_outline':'trash','do_not_disturb_on':'methodNone','donut_large':'cycle',
'edit_calendar':'calendar','edit':'notes','egg_alt':'egg','error_outline':'warning','error':'warning','event_busy':'calendarOff','event_note':'calendar','event_repeat':'calendarRange','event':'calendar','expand_less':'up','expand_more':'down',
'explore':'compass','face_retouching_natural':'face','filter_alt_off':'filterOff','fingerprint':'fingerprint','flag':'flag','format_quote':'quote','gavel':'gavel','grid_view':'methodOther','health_and_safety':'shield','heart_fill':'cuddle',
'hourglass_bottom':'hourglass','hub':'hub','info_outline':'info','info':'info','insights':'insights','inventory_2':'box','ios_share':'share','key':'key','label_outline':'tag','lightbulb':'bulb','link_off':'linkOff','list_alt':'list',
'local_fire_department':'streak','lock_open':'unlock','lock_outline':'privacy','logout':'logout','loop':'cycle','mail_outline':'mail','my_location':'goalTrack','nightlight':'sleep','north_east':'external',
'notifications_off':'bellOff','notifications_paused':'bellPause','open_in_new':'external','people':'partnerPair','person_outline':'person','person':'person','pets':'paw','picture_as_pdf':'pdf','pin':'pin','qr_code_2':'qr',
'refresh':'cycle','remove':'methodNone','repeat':'cycle','report_gmailerrorred':'warning','restore':'undo','schedule':'clock','school':'school','search':'search','show_chart':'insights','sick':'sick','spa':'basics','speed':'gauge','sticky_note_2':'notes',
'straighten':'ruler','sync':'cycle','timeline':'insights','today':'calendar','tune':'sliders','undo':'undo','vibration':'vibrate','visibility_off':'eyeOff','visibility':'eye','warning_amber':'warning','warning':'warning','water_drop':'flow','waves':'waves','workspace_premium':'medal'
}
all_glyphs=sorted({g for f in Path('D:/cyclecare/lib').rglob('*.dart') for g in re.findall(r'(?<!App)Icons\.([a-z0-9_]+)',f.read_text(encoding='utf8'))})
migrations=[]
for glyph in all_glyphs:
    canonical=re.sub(r'_(rounded|outlined|round)$','',glyph)
    name=direct.get(canonical) or material_map.get(glyph)
    if not name or name not in names:
        raise ValueError('Missing icon mapping: '+glyph)
    migrations.append({'existing_glyph':glyph,'new_semantic_name':name,'asset':f'assets/icons/{name}.svg'})
(A/'icons'/'existing-glyph-mapping.json').write_text(json.dumps(migrations,indent=2),encoding='utf8')
launcher='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128"><rect width="128" height="128" rx="32" fill="#793f58"/><path d="M64 94C38 76 29 66 35 49c6-17 25-13 29-2 4-11 23-15 29 2 6 17-3 27-29 45Z" fill="#f8d7db"/><path d="M64 34c-4-14 11-18 16-18 1 9-6 19-16 18Z" fill="#acc1a1"/><path d="M64 91V53" stroke="#793f58" stroke-width="4" stroke-linecap="round"/></svg>'
(A/'app-icon.svg').write_text(launcher,encoding='utf8')
print(json.dumps({'icons':len(manifest),'pets':len(pet_files),'root':str(ROOT)}))
