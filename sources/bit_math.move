module sapi_swap::bit_math {
    public fun closest_non_zero_bit(x: u256, bit: u8, swap_for_y: bool) : u16 {
        if (swap_for_y) {
            closest_non_zero_bit_to_the_right(x, bit)
        } else if (!swap_for_y) {
            closest_non_zero_bit_to_the_left(x, bit)
        } else {
            65535
        }
    }

    public fun closest_non_zero_bit_to_the_left(x: u256, bit: u8) : u16 {
        if (bit == 255) {
            return 65535
        };
        bit = bit + 1;
        x = x >> bit;
        if (x == 0) {
            65535
        } else {
            ((least_significant_bit(x) + bit) as u16)
        }
    }

    public fun closest_non_zero_bit_to_the_right(x: u256, bit: u8) : u16 {
        if (bit == 0) {
            return 65535
        };
        bit = bit - 1;
        let shift = 255 - bit;
        x = x << shift;
        if (x == 0) {
            65535
        } else {
            ((most_significant_bit(x) - shift) as u16)
        }
    }

   public fun least_significant_bit(x: u256): u8 {
        let lsb = 0;
        if (x << 128 != 0) {
            x = x << 128;
            lsb = 128;
        };
        if (x << 64 != 0) {
            x = x << 64;
            lsb = lsb + 64;
        };
        if (x << 32 != 0) {
            x = x << 32;
            lsb = lsb + 32;
        };
        if (x << 16 != 0) {
            x = x << 16;
            lsb = lsb + 16;
        };
        if (x << 8 != 0) {
            x = x << 8;
            lsb = lsb + 8;
        };
        if (x << 4 != 0) {
            x = x << 4;
            lsb = lsb + 4;
        };
        if (x << 2 != 0) {
            x = x << 2;
            lsb = lsb + 2;
        };
        if (x << 1 != 0) {
            lsb = lsb + 1;
        };
        255 - lsb
    }


    public fun most_significant_bit(x: u256) : u8 {
        let msb = 0;
        if (x > 0xffffffffffffffffffffffffffffffff) {
            x = x >> 128;
            msb = 128;
        };
        if (x > 0xffffffffffffffff) {
            x = x >> 64;
            msb = msb + 64;
        };
        if (x > 0xffffffff) {
            x = x >> 32;
            msb = msb + 32;
        };
        if (x > 0xffff) {
            x = x >> 16;
            msb = msb + 16;
        };
        if (x > 0xff) {
            x = x >> 8;
            msb = msb + 8;
        };
        if (x > 15) {
            x = x >> 4;
            msb = msb + 4;
        };
        if (x > 3) {
            x = x >> 2;
            msb = msb + 2;
        };
        if (x > 1) {
            msb = msb + 1;
        };
        msb
    }

    public fun significant_bit(x: u256, swap_for_y: bool) : u8 {
        if (swap_for_y) {
            most_significant_bit(x)
        } else {
            least_significant_bit(x)
        }
    }

}

