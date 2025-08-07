module sapi_swap::fp64_math {

    const EZERO_DIVISOR: u64 = 0;
    const E_U128_OVERFLOW: u64 = 1;
    const E_U64_OVERFLOW: u64 = 2;
    // Constants
    const MAX_U128: u256 = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF;

    public fun mul_div_round_up(a: u128, b: u128, c: u128): u128 {
        assert!(c != 0, EZERO_DIVISOR);
        let x = (a as u256);
        let y = (b as u256);
        let z = (c as u256);
        let mul_div_fp128 = x * y / z;
        if(x * y % z != 0) {
            mul_div_fp128 = mul_div_fp128 + 1; // add up the loss
        };
        assert!(mul_div_fp128 <= MAX_U128, E_U128_OVERFLOW);
        (mul_div_fp128 as u128)
    }

    public fun div_fp64_to_u64_round_up(fp64_numerator: u64, divisor: u128): u64 {
        assert!(divisor > 0, EZERO_DIVISOR);
        let numerator_fp128 = (fp64_numerator as u128);
        let quotient = (numerator_fp128 << 64) / divisor;
        let rounded_up: u128 =  if(divisor * quotient < numerator_fp128 << 64) {
            quotient + 1
        } else {
            quotient
        };
        // Ensure it fits in u64
        assert!(rounded_up <= 0xFFFFFFFFFFFFFFFF, E_U64_OVERFLOW);
        (rounded_up as u64)
    }

    public fun mul_fp64_to_u64_round_up(fp64_num: u64, multiplier: u128) : u64 {
        fp64_to_u64_round_up((fp64_num as u128) * multiplier)
    }

     fun fp64_to_u64_round_up(fp64_num: u128) : u64 {
        let num_u64 = if (fp64_num << 64 != 0) {
            (fp64_num >> 64) + 1
        } else {
            fp64_num >> 64
        };
        assert!(num_u64 <= 18446744073709551615, 902);
        (num_u64 as u64)
    }
}