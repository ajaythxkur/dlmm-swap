module sapi_swap::fee_config {
    use std::signer;
    friend sapi_swap::pool;

    const ENOT_OWNER: u64 = 0;
    const EFEE_LIMIT_EXCEED: u64 = 1;
    const EMAX_PROTOCOL_FEE_LIMIT_EXCEED: u64 = 2;
    const EREDUCTION_FACTOR_LIMIT_EXCEED: u64 = 3;
    const EFILTER_AFTER_DECAY: u64 = 4;

    // Constants
    const BASIS_POINTS: u128 = 10000;
    const FEE_PRECISION: u128 = 10000000000;
    const MAX_FEE: u256 = 100000000000000; // (basis_points * fee_precision)

    struct FeeConfiguration has key {
        max_protocol_fee: u128
    }

    struct FeeParams has store {
        base_fee: u128,
        bin_step: u32,
        filter_period: u64,
        decay_period: u64,
        reduction_factor: u32,
        variable_fee_control: u32,
        protocol_share: u128,
        max_volatility_accum: u32,
        volatility_accumulator: u32,
        volatility_ref: u32,
        index_ref: u32,
        last_update_time: u64,
    }

    public(friend) fun initialize(account: &signer, max_protocol_fee: u128) {
        assert!(signer::address_of(account) == @owner, ENOT_OWNER);
        assert!(max_protocol_fee <= BASIS_POINTS, EFEE_LIMIT_EXCEED);
        move_to(account, FeeConfiguration { max_protocol_fee });
    }

    public fun create_fee_params(base_factor: u128, bin_step: u32, filter_period: u64, decay_period: u64, reduction_factor: u32, variable_fee_control: u32, max_volatility_accum: u32, protocol_share: u128): FeeParams acquires FeeConfiguration {
        let base_fee = base_factor * (bin_step as u128) * FEE_PRECISION;
        validate_fee_params(base_fee, filter_period, decay_period, reduction_factor, protocol_share);
        FeeParams {
            base_fee,
            bin_step,
            filter_period,
            decay_period,
            reduction_factor,
            variable_fee_control,
            protocol_share,
            max_volatility_accum,
            volatility_accumulator: 0,
            volatility_ref: 0,
            index_ref: 0,
            last_update_time: 0,
        }
    }

    // Calculate fee from included	
    public fun get_included_fee_amount_from_net(amount: u64, base_fee: u128): u64 {
        let base_fee = (base_fee as u256);
        assert!(base_fee <= MAX_FEE, EFEE_LIMIT_EXCEED);
        let denominator = MAX_FEE - base_fee;
        ((((amount as u256) * base_fee + denominator - 1) / denominator) as u64)
    }

    // Calculate fee from gross	
    public fun get_fee_amount_from_gross(amount: u64, base_fee: u128): u64 {
        let base_fee = (base_fee as u256);
        assert!(base_fee <= MAX_FEE, EFEE_LIMIT_EXCEED);
        ((((amount as u256) * base_fee + (MAX_FEE - 1)) / MAX_FEE) as u64)
    }

    fun validate_fee_params(base_fee: u128, filter_period: u64, decay_period: u64, reduction_factor: u32, protocol_share: u128) acquires FeeConfiguration {
        let fee_config = borrow_global<FeeConfiguration>(@owner);
        assert!(protocol_share <= fee_config.max_protocol_fee, EMAX_PROTOCOL_FEE_LIMIT_EXCEED);
        assert!(reduction_factor <= 10000, EREDUCTION_FACTOR_LIMIT_EXCEED);
        assert!(filter_period < decay_period, EFILTER_AFTER_DECAY);
        assert!(base_fee <= (MAX_FEE as u128), EFEE_LIMIT_EXCEED);
    }
}