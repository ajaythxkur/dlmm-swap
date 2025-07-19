module sapi_swap::fp128_math {
    const EINVALID_BIN_STEP: u64 = 0;
    const EZERO_EXPONENT: u64 = 1;
    const EEXPONENT_TOO_LARGE: u64 = 2;
    const EEXPONENT_ZERO_RESULT: u64 = 3;
    const EFP128_OVERFLOW: u64 = 4;
    const EZERO_PRICE: u64 = 5;

    // Constants
    const MAX_U256: u256 = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF;

    public fun price_base_fp64(bin_step: u32): u128 {
        let bin_step = (bin_step as u128);
        assert!(bin_step > 0 && bin_step < 10000, EINVALID_BIN_STEP);
        (1 << 64) + ((bin_step << 64) / 10000) + 1 // 1 + bin_step
    }

    public fun power_fp64(base: u128, exp: u32, inverse: bool): u128 {
        if(exp == 0) {
            return 1 << 64 // 1
        };
        if(exp == 1 && !inverse) {
            return base
        };
        let base_fp128 = (base as u256) << 64;
        if(base_fp128 > 1 << 128) {
            base_fp128 = MAX_U256 / base_fp128;
            inverse = !inverse;
        };

        let price_fp128 = if(inverse) {
            MAX_U256 / unsigned_power_fp128(base_fp128, exp)
        } else {
            unsigned_power_fp128(base_fp128, exp)
        };
        let price_fp128 = price_fp128 + 1;
        assert!(price_fp128 >> 192 == 0, EFP128_OVERFLOW);
        let price_fp64 = ((price_fp128 >> 64) as u128);
        assert!(price_fp64 > 0, EZERO_PRICE);
        price_fp64
    }

    public fun unsigned_power_fp128(base: u256, exponent: u32): u256 {
        assert!(exponent > 0, EZERO_EXPONENT);
        assert!(exponent < (1 << 20), EEXPONENT_TOO_LARGE); // max 1048576 // half +- of middle bin to max/min bin

        let one_fp128 = 1u256 << 128;
        let result = one_fp128;
        
        if (exponent & 1 == 1) {
            result = (result * base) >> 128;
        };

        let base_pow = (base * base) >> 128;

        if (exponent & 2 == 2) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 4 == 4) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 8 == 8) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 16 == 16) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 32 == 32) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 64 == 64) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 128 == 128) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 256 == 256) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 512 == 512) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 1024 == 1024) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 2048 == 2048) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 4096 == 4096) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 8192 == 8192) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 16384 != 0) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 32768 == 32768) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 65536 == 65536) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 131072 == 131072) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 262144 == 262144) {
            result = (result * base_pow) >> 128;
        };

        base_pow = (base_pow * base_pow) >> 128;
        if (exponent & 524288 == 524288) {
            result = (result * base_pow) >> 128;
        };

        assert!(result > 0, EEXPONENT_ZERO_RESULT);
        result
    }
}