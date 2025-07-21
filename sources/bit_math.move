module sapi_swap::bit_math {
    const MAX_U16: u16 = 0xFFFF;

    public fun closest_non_zero_bit(bit_field: u256, start_index: u8, search_right: bool): u16 {
        if(search_right) {
            closest_non_zero_bit_to_the_right(bit_field, start_index)
        } else {
            closest_non_zero_bit_to_the_left(bit_field, start_index)
        }
    }

    public fun closest_non_zero_bit_to_the_right(bit_field: u256, start_index: u8): u16 {
        if(start_index == 0) {
           return MAX_U16
        };
        let left_shift_offset = 255 - start_index - 1;
        let shifted_bits = bit_field << left_shift_offset;
        if(shifted_bits == 0) {
            MAX_U16
        } else {
            ((most_significant_bit(shifted_bits) - left_shift_offset) as u16)
        }
    }

    public fun closest_non_zero_bit_to_the_left(bit_field: u256, start_index: u8): u16 {
        if(start_index == 255) {
            return MAX_U16
        };
        let shift_offset = start_index + 1;
        let shifted_bits = bit_field >> shift_offset;
        if(shifted_bits == 0) {
            MAX_U16
        } else {
            ((least_significant_bit(shifted_bits) + shift_offset) as u16)
        }
    }

    public fun most_significant_bit(bit_field: u256): u8 {
        let bit_index = 0;
        if(bit_field >= 1 << 128) {
            bit_field = bit_field >> 128;
            bit_index = 128;
        };
        if(bit_field >= 1 << 64) {
            bit_field = bit_field >> 64;
            bit_index = bit_index + 64;
        };
        if(bit_field >= 1 << 32) {
            bit_field = bit_field >> 32;
            bit_index = bit_index + 32;
        };
        if(bit_field >= 1 << 16) {
            bit_field = bit_field >> 16;
            bit_index = bit_index + 16
        };
        if(bit_field >= 1 << 8) {
            bit_field = bit_field >> 8;
            bit_index = bit_index + 8;
        };
        if(bit_field >= 1 << 4) {
            bit_field = bit_field >> 4;
            bit_index = bit_index + 4;
        };
        if(bit_field >= 1 << 2) {
            bit_field = bit_field >> 2;
            bit_index = bit_index + 2;
        };
        if(bit_field >= 2) {
            bit_index = bit_index + 1;
        };
        bit_index
    }

    public fun least_significant_bit(bit_field: u256): u8 {
        let bit_index = 0;
        if(bit_field << 128 != 0) {
            bit_field = bit_field << 128;
            bit_index = 128;
        };
        if(bit_field << 64 != 0) {
            bit_field = bit_field << 64;
            bit_index = bit_index + 64;
        };
        if(bit_field << 32 != 0) {
            bit_field = bit_field << 32;
            bit_index = bit_index + 32;
        };
        if(bit_field << 16 != 0) {
            bit_field = bit_field << 16;
            bit_index = bit_index + 16;
        };
        if(bit_field << 8 != 0) {
            bit_field = bit_field << 8;
            bit_index = bit_index + 8;       
        };
        if(bit_field << 4 != 0) {
            bit_field = bit_field << 4;
            bit_index = bit_index + 4;       
        };
        if(bit_field << 2 != 0) {
            bit_field = bit_field << 2;
            bit_index = bit_index + 2;       
        };
        if(bit_field << 1 != 0) {
            bit_index = bit_index + 1;       
        };
        255 - bit_index
    }

    public fun significant_bit(bit_field: u256, search_right: bool): u8 {
        if(search_right) {
            most_significant_bit(bit_field)
        } else {
            least_significant_bit(bit_field)
        }
    }
}