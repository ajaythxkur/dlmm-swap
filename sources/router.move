module sapi_swap::router {
    use std::signer;
    use std::vector;
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, Metadata, FungibleAsset};
    use aptos_token_objects::aptos_token::AptosToken;
    use sapi_swap::pool::{Self, Pool};
    use sapi_swap::pool_collection;

    const EEXCEED_MAX_BIN_ID: u64 = 0;
    const EACTIVE_BIN_OUT_OF_SLIPPAGE: u64 = 1;
    const ELIQ_BELOW_DESIRED: u64 = 2;
    const EBIN_ID_TOO_SMALL_FOR_DIFF: u64 = 3;
    const ENOT_POSITION_OWNER: u64 = 4;

    // Constants
    const MAX_BIN_ID: u32 = 1 << 24;

    public fun initialize(user: &signer, max_protocol_fee: u128) {
        pool::initialize(user, max_protocol_fee)
    }

    public fun register_pool(token_x: Object<Metadata>, token_y: Object<Metadata>, active_bin_id: u32, bin_step: u32, base_factor: u128, filter_period: u64, decay_period: u64, reduction_factor: u32, variable_fee_control: u32, max_volatility_accum: u32, protocol_share: u128): Object<Pool> {
        pool::register_pool(token_x, token_y, active_bin_id, bin_step, base_factor, filter_period, decay_period, reduction_factor, variable_fee_control, max_volatility_accum, protocol_share)
    } 

    public fun add_liquidity(pool_obj: Object<Pool>, asset_x: FungibleAsset, asset_y: FungibleAsset, bin_ids: vector<u32>, active_bin_id_desired: u32, active_bin_id_slippage: u32, liq_x: vector<u64>, liq_y: vector<u64>, amount_x_desired: u64, amount_y_desired: u64, lp_token_receiver: address): (Object<AptosToken>,FungibleAsset, FungibleAsset) {
        let active_bin_id = pool::active_bin_id(pool_obj);
        assert_active_bin_slippage(active_bin_id, active_bin_id_desired, active_bin_id_slippage);
        let i = 0;
        if(active_bin_id > active_bin_id_desired) {
            while(i < vector::length(&bin_ids)) {
                let bin_id = vector::borrow_mut(&mut bin_ids, i);
                *bin_id = *bin_id + active_bin_id - active_bin_id_desired;
                assert!(*bin_id < MAX_BIN_ID, EEXCEED_MAX_BIN_ID);
                i = i + 1;
            };
        } else {
            let bin_diff = active_bin_id_desired - active_bin_id;
            while(i < vector::length(&bin_ids)) {
                let bin_id = vector::borrow_mut(&mut bin_ids, i);
                assert!(*bin_id >= bin_diff, EBIN_ID_TOO_SMALL_FOR_DIFF);
                *bin_id = *bin_id - bin_diff;
                i = i + 1;
            };
        };
        let amount_x = fungible_asset::amount(&asset_x);
        let amount_y = fungible_asset::amount(&asset_y);
        let (refund_0, refund_1, token) = pool::create_position(pool_obj, asset_x, asset_y, bin_ids, liq_x, liq_y, lp_token_receiver);
        let refund_amount_x = fungible_asset::amount(&refund_0);
        let refund_amount_y = fungible_asset::amount(&refund_1);
        assert!(amount_x - refund_amount_x >= amount_x_desired, ELIQ_BELOW_DESIRED);
        assert!(amount_y - refund_amount_y >= amount_y_desired, ELIQ_BELOW_DESIRED);
        (token, refund_0, refund_1)
    }

    fun assert_active_bin_slippage(active_bin_id: u32, active_bin_id_desired: u32, active_bin_id_slippage: u32) {
        assert!(active_bin_id_desired < MAX_BIN_ID && active_bin_id_slippage < MAX_BIN_ID, EEXCEED_MAX_BIN_ID);
        assert!(active_bin_id <= active_bin_id_desired + active_bin_id_slippage && active_bin_id_desired <= active_bin_id + active_bin_id_slippage, EACTIVE_BIN_OUT_OF_SLIPPAGE);
    }

    // #[view]
    // public fun get_pool_bins_reserve_sizes(pool_obj: Object<Pool>, bin_ids: vector<u32>): (vector<u64>, vector<u64>) {
    //     let reserves_0 = vector::empty<u64>();
    //     let reserves_1 = vector::empty<u64>();
    //     vector::for_each(bin_ids, |bin_id| {
    //         let (size_0, size_1) = pool::pool_bin_reserve_size(pool_obj, bin_id);
    //         vector::push_back(&mut reserves_0, size_0);
    //         vector::push_back(&mut reserves_1, size_1);
    //     });
    //     (reserves_0, reserves_1)
    // }

    public fun update_liquidity(user: &signer, token: Object<AptosToken>, asset_x: FungibleAsset, asset_y: FungibleAsset, liq_x: vector<u64>, liq_y: vector<u64>, amount_x_desired: u64, amount_y_desired: u64): (FungibleAsset, FungibleAsset) {
        let amount_x = fungible_asset::amount(&asset_x);
        let amount_y = fungible_asset::amount(&asset_y);
        assert!(object::is_owner(token, signer::address_of(user)), ENOT_POSITION_OWNER);
        let (refund_0, refund_1) = pool::update_position(token, asset_x, asset_y, liq_x, liq_y);
        let refund_amount_x = fungible_asset::amount(&refund_0);
        let refund_amount_y = fungible_asset::amount(&refund_1);
        assert!(amount_x - refund_amount_x >= amount_x_desired, ELIQ_BELOW_DESIRED);
        assert!(amount_y - refund_amount_y >= amount_y_desired, ELIQ_BELOW_DESIRED);
        (refund_0, refund_1)
    }

    // #[view]
    // public fun get_token_bins_with_shares(token: Object<AptosToken>): (vector<u32>, vector<u64>) {
    //     let (_, position) = pool_collection::get_token_property_values(token);
    //     pool_collection::get_position_bins_and_shares(position)
    // }

    // #[view]
    // public fun get_token_bins_with_shares_multiple(tokens: vector<Object<AptosToken>>): (vector<vector<u32>>, vector<vector<u64>>) {
    //     let bin_ids = vector::empty<vector<u32>>();
    //     let bin_shares = vector::empty<vector<u64>>();
    //     vector::for_each(tokens, |token| {
    //         let (ids, shares) = get_token_bins_with_shares(token);
    //         vector::push_back(&mut bin_ids, ids);
    //         vector::push_back(&mut bin_shares, shares);
    //     });
    //     (bin_ids, bin_shares)
    // }

    // public fun remove_liquidity(user: &signer, token: Object<AptosToken>, share_percent: vector<u64>, amount_x_desired: u64, amount_y_desired: u64): (FungibleAsset, FungibleAsset) {
    //     let (asset_x, asset_y) = pool::burn(token, share_percent, address_of(user));
    //     let amount_x = fungible_asset::amount(&asset_x);
    //     let amount_y = fungible_asset::amount(&asset_y);
    //     assert!(amount_x >= amount_x_desired, ELiquidityBelowDesiredAmount);
    //     assert!(amount_y >= amount_y_desired, ELiquidityBelowDesiredAmount);
    //     (asset_x, asset_y)
    // }

    // public fun close_position(user: &signer, token: Object<AptosToken>, amount_x_desired: u64, amount_y_desired: u64): (FungibleAsset, FungibleAsset) {
    //     let (asset_x, asset_y) = pool::close(token, address_of(user));
    //     let amount_x = fungible_asset::amount(&asset_x);
    //     let amount_y = fungible_asset::amount(&asset_y);
    //     assert!(amount_x >= amount_x_desired, ELiquidityBelowDesiredAmount);
    //     assert!(amount_y >= amount_y_desired, ELiquidityBelowDesiredAmount);
    //     (asset_x, asset_y)
    // }

    // public fun swap_exact_x_for_y(pool_obj: Object<Pool>, asset_x: FungibleAsset, amount_y_desired: u64): FungibleAsset {
    //     let asset_y = pool::swap_x_for_y(pool_obj, asset_x);
    //     assert!(fungible_asset::amount(&asset_y) >= amount_y_desired, EInsufficientOutputAmount);
    //     asset_y
    // } 

    // public fun swap_exact_y_for_x(pool_obj: Object<Pool>, asset_y: FungibleAsset, amount_x_desired: u64): FungibleAsset {
    //     let asset_x = pool::swap_y_for_x(pool_obj, asset_y);
    //     assert!(fungible_asset::amount(&asset_x) >= amount_x_desired, EInsufficientOutputAmount);
    //     asset_x
    // } 

    // public fun remove_liquidity_v2(user: &signer, token: Object<AptosToken>, bin_ids: vector<u32>, shares_percent: vector<u64>, amount_x_desired: u64, amount_y_desired: u64): (FungibleAsset, FungibleAsset) {
    //     let (asset_x, asset_y) = pool::burn_v2(token, bin_ids, shares_percent, address_of(user));
    //     let amount_x = fungible_asset::amount(&asset_x);
    //     let amount_y = fungible_asset::amount(&asset_y);
    //     assert!(amount_x >= amount_x_desired, EInsufficientOutputAmount);
    //     assert!(amount_y >= amount_y_desired, EInsufficientOutputAmount);
    //     (asset_x, asset_y)
    // }
}