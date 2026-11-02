from pathlib import Path
import shutil,json,hashlib
root=Path(__file__).parent
source=Path('C:/Users/lekhan hr/.codex/generated_images/01a18d17-27c0-7882-bdf7-5804f68d14f8')
files={'luna-bunny':'exec-7a96c405-38f9-422c-892d-ec73818315ba.png','miso-cat':'exec-3d251a33-925f-4f52-8d94-f05444948046.png','maple-bear':'exec-ae2927b9-dd39-4c53-ab86-91610389b3f7.png','pip-fox':'exec-eed71af1-4610-4c19-82f4-e2b7fd7e610c.png'}
dest=root/'assets/pets/cleanplates';dest.mkdir(parents=True,exist_ok=True)
records=[]
for name,file in files.items():
    target=dest/(name+'.png');shutil.copyfile(source/file,target)
    records.append({'name':name,'source_reference':'../'+name+'.png','generated_cleanplate':target.name,'tool':'built-in image_gen edit','purpose':'hidden torso pixels revealed when front limbs move; not a replacement face','sha256':hashlib.sha256(target.read_bytes()).hexdigest()})
(dest/'provenance.json').write_text(json.dumps(records,indent=2))
print('Saved four generated torso cleanplates. Original hero PNGs remain untouched.')
