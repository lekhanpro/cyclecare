from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
root = Path(__file__).parent
font = ImageFont.truetype('C:/Windows/Fonts/arial.ttf', 20)
title = ImageFont.truetype('C:/Windows/Fonts/arialbd.ttf', 34)
files = sorted((root/'references').glob('my-calendar-simpleinnovation-*.png'))
board = Image.new('RGB', (1504, 1840), '#f7f2ef')
d = ImageDraw.Draw(board)
d.text((48,30), 'MY CALENDAR / OFFICIAL GOOGLE PLAY SCREENSHOTS', font=title, fill='#382d34')
d.text((48,82), 'SimpleInnovation · com.lbrc.PeriodCalendar · Captured 30 October 2026 · Reference only',font=font,fill='#665760')
for index, file in enumerate(files):
    im = Image.open(file).convert('RGB')
    im.thumbnail((332, 766))
    x = 44 + (index%4)*365
    y = 145 + (index//4)*827
    board.paste(im,(x+(332-im.width)//2,y))
    d.text((x,y+775),f'{index+1:02d}  Original store artwork',font=font,fill='#665760')
board.save(root/'references'/'my-calendar-official-board.jpg',quality=94)
print(root/'references'/'my-calendar-official-board.jpg')
