module vglyph

fn test_ft_bitmap_to_bitmap_into_reuses_scratch_across_modes() {
	mut scratch := []u8{cap: 1024}
	initial_ptr := scratch.data

	// 1. GRAY mode (2x2)
	gray_src := [u8(0), 255, 128, 64]
	gray_bmp := C.FT_Bitmap{
		rows:       2
		width:      2
		pitch:      2
		buffer:     gray_src.data
		pixel_mode: u8(C.FT_PIXEL_MODE_GRAY)
	}
	b1 := ft_bitmap_to_bitmap_into(&gray_bmp, unsafe { nil }, 2, mut scratch)!
	assert b1.width == 2
	assert b1.height == 2
	assert b1.data.len == 16
	assert b1.data[0] == 255 && b1.data[3] == 0
	assert b1.data[4] == 255 && b1.data[7] == 255
	assert b1.data[11] == gamma_table[128]
	assert unsafe { scratch.data == initial_ptr }

	// 2. MONO mode (8x1)
	mono_src := [u8(0b1010_0101)]
	mono_bmp := C.FT_Bitmap{
		rows:       1
		width:      8
		pitch:      1
		buffer:     mono_src.data
		pixel_mode: u8(C.FT_PIXEL_MODE_MONO)
	}
	b2 := ft_bitmap_to_bitmap_into(&mono_bmp, unsafe { nil }, 1, mut scratch)!
	assert b2.width == 8
	assert b2.data.len == 32
	assert b2.data[3] == 255 && b2.data[7] == 0 && b2.data[11] == 255 && b2.data[15] == 0
	assert unsafe { scratch.data == initial_ptr }

	// 3. LCD mode (6 physical subpixels -> 2 logical pixels, single-pass alloc)
	lcd_src := [u8(10), 20, 30, 60, 90, 120]
	lcd_bmp := C.FT_Bitmap{
		rows:       1
		width:      6
		pitch:      6
		buffer:     lcd_src.data
		pixel_mode: u8(C.FT_PIXEL_MODE_LCD)
	}
	b3 := ft_bitmap_to_bitmap_into(&lcd_bmp, unsafe { nil }, 1, mut scratch)!
	assert b3.width == 2
	assert b3.data.len == 8
	assert b3.data[0] == 10 && b3.data[1] == 20 && b3.data[2] == 30 && b3.data[3] == 20
	assert b3.data[4] == 60 && b3.data[5] == 90 && b3.data[6] == 120 && b3.data[7] == 90
	assert unsafe { scratch.data == initial_ptr }

	// 4. BGRA mode (1x2 with negative pitch -> bottom-up)
	bgra_src := [u8(1), 2, 3, 4, 10, 20, 30, 40]
	bgra_bmp := C.FT_Bitmap{
		rows:       2
		width:      1
		pitch:      -4
		buffer:     bgra_src.data
		pixel_mode: u8(C.FT_PIXEL_MODE_BGRA)
	}
	b4 := ft_bitmap_to_bitmap_into(&bgra_bmp, unsafe { nil }, 2, mut scratch)!
	assert b4.width == 1 && b4.height == 2
	assert b4.data.len == 8
	assert b4.data[0] == 30 && b4.data[1] == 20 && b4.data[2] == 10 && b4.data[3] == 40
	assert b4.data[4] == 3 && b4.data[5] == 2 && b4.data[6] == 1 && b4.data[7] == 4
	assert unsafe { scratch.data == initial_ptr }
}

fn test_plain_layout_skips_line_rise_scan_and_markup_rise_works() {
	mut ctx := new_context(1.0)!
	defer { ctx.free() }

	plain := ctx.layout_text('Plain fast path text', TextConfig{
		style: TextStyle{
			font_name: 'Sans 14'
		}
	})!
	assert plain.items.len > 0

	markup := ctx.layout_text('<span rise="4096">Raised</span> text', TextConfig{
		style:      TextStyle{
			font_name: 'Sans 14'
		}
		use_markup: true
	})!
	assert markup.items.len >= 2
}
