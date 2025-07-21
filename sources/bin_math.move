module sapi_swap::bin_math {
    use aptos_std::math64;
    use sapi_swap::fp128_math;

    const EEXCEED_MAX_BIN_ID: u64 = 0;
    const ELIQUIDITY_OVERFLOW: u64 = 1;
    const EUNEXPECTED_X_FOR_LEFT_BIN: u64 = 2;
    const EUNEXPECTED_Y_FOR_RIGHT_BIN: u64 = 3;
    const EZERO_BIN_LIQ: u64 = 4;
    // Constants
    const MAX_BIN_ID: u32 = 1 << 24;
    const MIDDLE_BIN_ID: u32 = MAX_BIN_ID / 2;

    public fun get_price_from_bin_id_fp64(bin_id: u32, bin_step: u32): u128 {
        assert!(bin_id < MAX_BIN_ID, EEXCEED_MAX_BIN_ID);
        let (distance, inverse) = if(bin_id < MIDDLE_BIN_ID) {
            (MIDDLE_BIN_ID - bin_id, true)
        } else {
            (bin_id - MIDDLE_BIN_ID, false)
        };
        if(distance == 0) {
            return 1 << 64 // 1
        };
        std::debug::print(&distance);
        fp128_math::power_fp64(
            fp128_math::price_base_fp64(bin_step),
            distance,
            inverse
        )
    }

    public fun get_liquidity_fp64(x: u64, y: u64, price: u128): u128 {
        let liquidity: u256 = 0;
        // L = x*p + y
        if(x > 0) {
            liquidity = (x as u256) * (price as u256)
        };
        if(y > 0) {
            liquidity = liquidity + ((y as u256) << 64)
        };
        assert!(liquidity <= (1 << 128) - 1, ELIQUIDITY_OVERFLOW);
        (liquidity as u128)
    }

    public fun compute_effective_amounts_in(shares: u128, expected_shares: u128, x: u64, y: u64, price: u128): (u64, u64) {
        if(shares > expected_shares) {
            let diff = shares - expected_shares;
            let max_reduction_x = diff;
            let max_reduction_y = max_reduction_x >> 64;
            if(max_reduction_y != 0) {
                let amount_y = math64::min((max_reduction_y as u64), y);
                y = y - amount_y;
                max_reduction_x = diff - (max_reduction_y << 64); 
            };
            if(max_reduction_x >= price) {
                let amount_x = math64::min(((max_reduction_x / price) as u64), x);
                x = x - amount_x;
            };
        };
        (x, y)
    }

    public fun assert_correct_liq_direction(x: u64, y: u64, active_id: u32, bin_id: u32) {
        if(active_id > bin_id) {
            assert!(x == 0, EUNEXPECTED_X_FOR_LEFT_BIN);
        };
        if(active_id < bin_id)  {
            assert!(y == 0, EUNEXPECTED_Y_FOR_RIGHT_BIN);
        };
    }

    public fun get_amounts_out_from_shares(reserves_x: u64, reserves_y: u64, share: u128, bin_liquidity: u128): (u64, u64) {
        let amount_x = 0;
        let amount_y = 0;
        assert!(bin_liquidity != 0, EZERO_BIN_LIQ);
        if(reserves_x > 0) {
            amount_x = ((share * (reserves_x as u128) / bin_liquidity) as u64);
        };
        if(reserves_y > 0) {
            amount_y = ((share * (reserves_y as u128) / bin_liquidity) as u64);
        };
        (amount_x, amount_y)
    }
}