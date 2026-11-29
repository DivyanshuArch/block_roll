import zlib, struct, os

def read_png_rgba(filename):
    with open(filename, 'rb') as f:
        data = f.read()
    pos = 8
    idat = bytearray()
    w, h = 0, 0
    while pos < len(data):
        length = struct.unpack('>I', data[pos:pos+4])[0]
        ctype = data[pos+4:pos+8]
        cdata = data[pos+8:pos+8+length]
        pos += 8 + length + 4
        if ctype == b'IHDR':
            w, h, bitdepth, colortype, comp, filt, inter = struct.unpack('>IIBBBBB', cdata)
            assert bitdepth == 8 and colortype == 6
        elif ctype == b'IDAT':
            idat.extend(cdata)
        elif ctype == b'IEND':
            break

    raw = zlib.decompress(idat)
    # unfilter scanlines
    bytes_per_pixel = 4
    stride = w * bytes_per_pixel
    pixels = bytearray(w * h * bytes_per_pixel)
    raw_pos = 0
    
    prev_row = bytearray(stride)
    current_row = bytearray(stride)
    
    for y in range(h):
        filter_type = raw[raw_pos]
        raw_pos += 1
        row_raw = raw[raw_pos:raw_pos+stride]
        raw_pos += stride
        
        if filter_type == 0: # None
            current_row[:] = row_raw
        elif filter_type == 1: # Sub
            for x in range(stride):
                left = current_row[x - bytes_per_pixel] if x >= bytes_per_pixel else 0
                current_row[x] = (row_raw[x] + left) & 0xff
        elif filter_type == 2: # Up
            for x in range(stride):
                up = prev_row[x]
                current_row[x] = (row_raw[x] + up) & 0xff
        elif filter_type == 3: # Average
            for x in range(stride):
                left = current_row[x - bytes_per_pixel] if x >= bytes_per_pixel else 0
                up = prev_row[x]
                current_row[x] = (row_raw[x] + ((left + up) >> 1)) & 0xff
        elif filter_type == 4: # Paeth
            for x in range(stride):
                left = current_row[x - bytes_per_pixel] if x >= bytes_per_pixel else 0
                up = prev_row[x]
                up_left = prev_row[x - bytes_per_pixel] if x >= bytes_per_pixel else 0
                p = left + up - up_left
                pa = abs(p - left)
                pb = abs(p - up)
                pc = abs(p - up_left)
                if pa <= pb and pa <= pc:
                    pred = left
                elif pb <= pc:
                    pred = up
                else:
                    pred = up_left
                current_row[x] = (row_raw[x] + pred) & 0xff
        
        pixels[y*stride:(y+1)*stride] = current_row
        prev_row[:] = current_row
        
    return w, h, pixels

def write_png_rgba(filename, w, h, pixels):
    bytes_per_pixel = 4
    stride = w * bytes_per_pixel
    raw = bytearray()
    for y in range(h):
        raw.append(0) # Filter type 0: None
        raw.extend(pixels[y*stride:(y+1)*stride])
    compressed = zlib.compress(raw)
    
    def chunk(ctype, cdata):
        return struct.pack('>I', len(cdata)) + ctype + cdata + struct.pack('>I', zlib.crc32(ctype + cdata) & 0xffffffff)
    
    ihdr = struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)
    out = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + chunk(b'IDAT', compressed) + chunk(b'IEND', b'')
    with open(filename, 'wb') as f:
        f.write(out)

src = '/home/div/.gemini/antigravity/brain/ba9fe94f-1288-4ab7-95d8-7833f35fddae/.user_uploaded/media_1795950424891.png'
w, h, px = read_png_rgba(src)
print(f'Decoded source: {w}x{h}')

os.makedirs('assets/UI/custom_buttons', exist_ok=True)

# The image is 577 x 353
# The 4 buttons are positioned along the bottom:
# Let's inspect rows around y = 230 to 345
# We can crop the 4 distinct buttons:
# Button 1 (BUILD - Green): approx x from 10 to 140
# Button 2 (DESTROY - Red): approx x from 150 to 285
# Button 3 (PLAY - Yellow): approx x from 295 to 425
# Button 4 (RESTART - Blue): approx x from 435 to 570
# y range: 232 to 346 (height approx 114)

def crop(x0, y0, cw, ch):
    out = bytearray(cw * ch * 4)
    for row in range(ch):
        src_start = ((y0 + row) * w + x0) * 4
        src_end = src_start + cw * 4
        dst_start = row * cw * 4
        out[dst_start:dst_start + cw * 4] = px[src_start:src_end]
    return out

# Let's write the cropped buttons
btn_y0 = 232
btn_h = 114

b1 = crop(8, btn_y0, 132, btn_h)
write_png_rgba('assets/UI/custom_buttons/button_build.png', 132, btn_h, b1)

b2 = crop(150, btn_y0, 132, btn_h)
write_png_rgba('assets/UI/custom_buttons/button_destroy.png', 132, btn_h, b2)

b3 = crop(293, btn_y0, 132, btn_h)
write_png_rgba('assets/UI/custom_buttons/button_play.png', 132, btn_h, b3)

b4 = crop(435, btn_y0, 132, btn_h)
write_png_rgba('assets/UI/custom_buttons/button_restart.png', 132, btn_h, b4)

print('Successfully extracted custom UI buttons into assets/UI/custom_buttons!')
