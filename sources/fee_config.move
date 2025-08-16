//// https://docs.meteora.ag/overview/products/dlmm/4-dlmm-fee-calculation
module sapi_swap::fee_config {
    use std::signer;
    use aptos_framework::timestamp;
    friend sapi_swap::pool;
    use std::string;        

    const ENOT_OWNER: u64 = 0;
    const EFEE_LIMIT_EXCEED: u64 = 1;
    const EMAX_PROTOCOL_FEE_LIMIT_EXCEED: u64 = 2;
    const EREDUCTION_FACTOR_LIMIT_EXCEED: u64 = 3;
    const EFILTER_AFTER_DECAY: u64 = 4;

    // Constants
    const BASIS_POINTS: u128 = 10000;
    const FEE_PRECISION: u128 = 10000000000;
    const MAX_FEE: u256 = 10000000000000000000; // (basis_points * fee_precision) one zero added for 10%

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

    public fun get_fee_amount(arg0: u64, arg1: u128) : u64 {
        let v0 = (arg1 as u256);
        assert!(v0 <= 100000000000000000, 105);
        let v1 = 1000000000000000000 - v0;
        ((((arg0 as u256) * v0 + v1 - 1) / v1) as u64)
    }

    // Calculate fee from gross	
    public fun get_fee_amount_from(arg0: u64, arg1: u128) : u64 {
        let v0 = (arg1 as u256);
        assert!(v0 <= 100000000000000000, 105);
        ((((arg0 as u256) * v0 + 999999999999999999) / 1000000000000000000) as u64)
    }

    fun validate_fee_params(base_fee: u128, filter_period: u64, decay_period: u64, reduction_factor: u32, protocol_share: u128) acquires FeeConfiguration {
        let fee_config = borrow_global<FeeConfiguration>(@owner);
        assert!(protocol_share <= fee_config.max_protocol_fee, EMAX_PROTOCOL_FEE_LIMIT_EXCEED);
        assert!(reduction_factor <= 10000, EREDUCTION_FACTOR_LIMIT_EXCEED);
        assert!(filter_period < decay_period, EFILTER_AFTER_DECAY);
        assert!(base_fee <= (MAX_FEE as u128), EFEE_LIMIT_EXCEED);
    }

    public(friend) fun update_references(fee_params: &mut FeeParams, bin_id: u32) {
        let current_time = timestamp::now_seconds();
        let time_diff_last_update = current_time - fee_params.last_update_time;
        if(time_diff_last_update >= fee_params.decay_period) {
            // reset
            fee_params.index_ref = bin_id;
            fee_params.volatility_ref = 0;
        } else if(time_diff_last_update >= fee_params.filter_period) {
            fee_params.index_ref = bin_id;
            fee_params.volatility_ref = compute_new_volatility_ref(fee_params);
        };
        fee_params.last_update_time = current_time;
    }

    fun compute_new_volatility_ref(fee_params: &FeeParams): u32 {
        (fee_params.volatility_accumulator * fee_params.reduction_factor) / 10000
    }

    public fun get_total_fee(fee_params: &FeeParams) : u128 {
        fee_params.base_fee + get_variable_fee(fee_params)
    }

    public fun get_variable_fee(fee_params: &FeeParams): u128 {
        let fee = 0;
        if(fee_params.variable_fee_control != 0) {
            let product = (fee_params.volatility_accumulator as u128) * (fee_params.bin_step as u128);
            fee = (product * product * (fee_params.variable_fee_control as u128) + 99) / 100;
        };
        fee
    }

     public(friend) fun update_volatility_accumulator(fee_params: &mut FeeParams, bin_id: u32): u32 {
        let volatility_accum = fee_params.volatility_ref + compute_newly_introduced_volatility(fee_params.index_ref, bin_id); //* 10000;
        if(volatility_accum > fee_params.max_volatility_accum) {
            volatility_accum = fee_params.max_volatility_accum;
        };
        fee_params.volatility_accumulator = volatility_accum;
        volatility_accum
    }

    public fun compute_newly_introduced_volatility(index_ref: u32, bin_id: u32): u32 {
        if(bin_id > index_ref) {
            bin_id - index_ref
        } else {
            index_ref - bin_id
        }
    }

    public fun get_protocol_fee_amount_x_y(fee_params: &FeeParams, fee_x: u64, fee_y: u64) : (u64, u64) {
        (
            ((((fee_x as u128) * fee_params.protocol_share) / 10000) as u64), 
            ((((fee_y as u128) * fee_params.protocol_share) / 10000) as u64)
        )
    }

    public fun get_index_ref(fee_params: &FeeParams): u32 {
        fee_params.index_ref
    }

    public fun get_volatility_ref(fee_params: &FeeParams): u32 {
        fee_params.volatility_ref
    }
}