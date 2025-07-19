module sapi_swap::fp64_math {

    const EZERO_DIVISOR: u64 = 0;
    const E_U128_OVERFLOW: u64 = 1;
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
}