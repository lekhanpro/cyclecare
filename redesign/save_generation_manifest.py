from pathlib import Path
import json

specs=[
('luna-bunny','a tiny cream bunny with tall rounded ears, dusty pink inner ears, a small soft sage-green leaf-shaped neckerchief tied on its left, round chubby sitting body, tiny paws, short legs, little bobtail visible on right, very subtle peach cheek blush'),
('miso-cat','a tiny warm blue-grey cat with triangular rounded ears, lighter ivory muzzle and tummy, soft pink inner ears, small dusty pink bandana tied on its left, curved thick tail visible on right, round chubby sitting body, tiny paws, subtle peach cheek blush'),
('maple-bear','a tiny warm caramel brown bear with small round ears, lighter cream muzzle and tummy, a small sage-green neckerchief tied on its left, round chubby sitting body, tiny paws, short legs, subtle peach cheek blush'),
('pip-fox','a tiny muted terracotta orange fox with tall triangular rounded ears, cream cheek tufts and tummy, big rounded cream-tipped tail curved around its right, a small dusty mauve neckerchief tied on its left, round chubby sitting body, tiny paws, subtle peach cheek blush')
]
items=[]
for name,subject in specs:
    prompt=f'Use case: stylized-concept. Asset type: polished production mascot illustration for CycleCare, a gentle menstrual wellbeing mobile app. Primary request: one original companion character: {subject}. Style/medium: beautifully art-directed premium soft 3D clay illustration with matte velvety ceramic finish and minimal sculpted forms; warm tactile nursery-toy quality but sophisticated restrained palette, not glossy plastic, no fur strands. Face: exactly two tiny dark brown vertical oval eyes, a tiny nose, a simple tender smile, peaceful friendly personality. Composition: single full-body front-facing character sitting, occupying 80% of a square canvas, perfectly centered with generous transparent padding, front-facing at eye level with very slight perspective showing body volume. Soft diffuse upper-left studio light and delicate self-shadowing; no backdrop or ground plane, no floor, no surrounding props, no lettering, no logos, no watermark, no hearts around character, no frame. Transparent background with clean alpha edges. Colour story must be dusty pastel, calm and cozy. This character belongs to a consistent four-character collection with matching proportions and facial features.'
    items.append({'name':name,'file':name+'.png','prompt':prompt})
out=Path(__file__).parent/'assets/pets/generation-prompts.json'
out.write_text(json.dumps({'tool':'built-in image_gen','transparent_background':True,'assets':items},indent=2),encoding='utf8')
print('Saved exact generation prompts for four delivered assets.')
