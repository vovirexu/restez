# Window layout for the installer, read by dmgbuild.
#
#   make dist          builds dist/restez.zip and dist/restez.dmg
#
# Icon positions are Finder points: the app on the left, the Applications
# alias on the right, the arrow in docs/dmg-background.png between them.
# dmgbuild copies restez.app from the repo root, so run this after make build
# and the bundle step (make dist does both).

files = ["restez.app"]
symlinks = {"Applications": "/Applications"}

background = "docs/dmg-background.png"

window_rect = ((220, 160), (640, 400))
default_view = "icon-view"
icon_size = 112
text_size = 12

show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False

icon_locations = {
    "restez.app": (168, 195),
    "Applications": (472, 195),
}
