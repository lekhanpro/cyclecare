"""The colours a symbol may use, by class name. Flat fills, no outlines.

Shared by the contact sheet and the compiler, so what is judged is what ships.
"""
COLOURS = {
    # people
    'skin': '#DFA283', 'skin2': '#C98465', 'hair': '#4B2B38', 'hair2': '#6B4152', 'lip': '#C4525F', 'blush': '#EE8B7C',
    'cloth': '#9C7BE0', 'cloth2': '#7F5CC9',
    # faces that stand for a mood
    'face': '#FFB868', 'face2': '#F79A4B', 'dark': '#53291F',
    # things
    'red': '#EA4B5B', 'red2': '#B9293F', 'pink': '#FF9DB0', 'orange': '#FF8A4C', 'yellow': '#FFCF56', 'cream': '#FFF1DC',
    'green': '#6DB88B', 'green2': '#48946A', 'sick': '#A9C96F', 'teal': '#3FA9A2', 'sky': '#8CCBF2', 'blue': '#4C93DB',
    'navy': '#38507F', 'violet': '#9C7BE0', 'violet2': '#7F5CC9', 'lilac': '#CDBBF3', 'brown': '#B4754A', 'brown2': '#7A4527',
    'grey': '#A9A3AE', 'silver': '#DCD8E0', 'white': '#FFFFFF',
}
# Where it hurts: three soft circles, never a target drawn on somebody.
ALPHA = {'hurt1': ('#EA4B5B', 0.26), 'hurt2': ('#EA4B5B', 0.45), 'hurt3': ('#E0303F', 1.0),
         'shade': ('#53291F', 0.14), 'light': ('#FFFFFF', 0.55)}
# The disc behind, light and dark.
DISC = {'violet': ('#EEE7FB', '#4A3F5E'), 'peach': ('#FFEBDA', '#5B463B'), 'rose': ('#FFE3E8', '#5C3B45'),
        'blue': ('#E1F0FC', '#3A4A5C'), 'green': ('#E2F3E7', '#3B5045'), 'yellow': ('#FFF3D2', '#574B33'),
        'teal': ('#DDF3F1', '#35504F'), 'grey': ('#F0EDF2', '#48424D')}


def css(dark=False):
    fills = ''.join(f'.{k}{{fill:{v}}}.l-{k}{{fill:none;stroke:{v};stroke-linecap:round;stroke-linejoin:round}}'
                    for k, v in COLOURS.items())
    return fills + ''.join(f'.{k}{{fill:{c};fill-opacity:{a}}}' for k, (c, a) in ALPHA.items())
