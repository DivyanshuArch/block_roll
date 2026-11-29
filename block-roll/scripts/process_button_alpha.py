import sys, os
from extract_ui_assets import read_png_rgba, write_png_rgba

# Background teal color in the image: approx R: 70..115, G: 140..175, B: 130..165
# We can do a flood-fill from the 4 corners to make the background perfectly transparent (alpha = 0)!

def flood_fill_transparency(w, h, px):
    bg_r, bg_g, bg_b = px[0], px[1], px[2]
    visited = [False] * (w * h)
    queue = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]
    
    def color_dist(r1, g1, b1, r2, g2, b2):
        return max(abs(r1 - r2), abs(g1 - g2), abs(b1 - b2))

    for qx, qy in queue:
        visited[qy * w + qx] = True

    head = 0
    while head < len(queue):
        x, y = queue[head]
        head += 1
        
        idx = (y * w + x) * 4
        r, g, b = px[idx], px[idx+1], px[idx+2]
        
        # If color is close to background diorama teal/grey
        # Teal background is roughly around (94, 163, 145) or grid lines
        # Button border is dark green/red/yellow/blue or black, so diff > 25
        diff = color_dist(r, g, b, 94, 163, 145)
        diff_corner = color_dist(r, g, b, bg_r, bg_g, bg_b)
        
        if diff < 38 or diff_corner < 35:
            # Set alpha to 0
            px[idx + 3] = 0
            
            for nx, ny in [(x+1, y), (x-1, y), (x, y+1), (x, y-1)]:
                if 0 <= nx < w and 0 <= ny < h:
                    nidx = ny * w + nx
                    if not visited[nidx]:
                        visited[nidx] = True
                        queue.append((nx, ny))

for btn in ['button_build.png', 'button_destroy.png', 'button_play.png', 'button_restart.png']:
    path = os.path.join('assets/UI/custom_buttons', btn)
    w, h, px = read_png_rgba(path)
    flood_fill_transparency(w, h, px)
    write_png_rgba(path, w, h, px)
    print(f'Processed transparency for {btn}')

