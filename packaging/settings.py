import os
format = 'UDZO'
filesystem = 'HFS+'
files = [os.path.abspath('RawGo.app')]
symlinks = {'Applications': '/Applications'}
icon = os.path.abspath('assets/RawGo.icns')
background = os.path.abspath('work/install.png')
window_rect = ((220, 140), (660, 390))
icon_locations = {'RawGo.app': (169, 208), 'Applications': (491, 208)}
icon_size = 104
text_size = 14
show_icon_preview = True
