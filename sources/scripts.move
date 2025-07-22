module sapi_swap::scripts {
    use std::signer::address_of;
    use std::vector;
    use aptos_framework::object::Object;
    use aptos_framework::fungible_asset::Metadata;
    use aptos_framework::primary_fungible_store;
    use aptos_token_objects::aptos_token::AptosToken;
    use sapi_swap::router;
    use sapi_swap::pool_collection;
    use sapi_swap::pool::{Self, Pool};
    use sapi_swap::fa_helper;

    public entry fun initialize(user: &signer, max_protocol_fee: u128) {
        router::initialize(user, max_protocol_fee);
    }

    public entry fun register_pool_with_params(_: &signer, token_x: Object<Metadata>, token_y: Object<Metadata>, active_bin_id: u32, bin_step: u32, base_factor: u128, filter_period: u64, decay_period: u64, reduction_factor: u32, variable_fee_control: u32, max_volatility_accum: u32, protocol_share: u128) {
        router::register_pool(token_x, token_y, active_bin_id, bin_step, base_factor, filter_period, decay_period, reduction_factor, variable_fee_control, max_volatility_accum, protocol_share);
    } 

    public entry fun add_liquidity(user: &signer, pool_obj: Object<Pool>, amount_x: u64, amount_y: u64, bin_ids: vector<u32>, active_bin_id_desired: u32, active_bin_id_slippage: u32, liq_0: vector<u64>, liq_1: vector<u64>, amount_x_desired: u64, amount_y_desired: u64) {
        let (token_x, token_y) = pool::pool_assets(pool_obj);
        let user_addr = address_of(user);
        let (_, asset_x, asset_y) = router::add_liquidity(pool_obj, primary_fungible_store::withdraw(user, token_x, amount_x), primary_fungible_store::withdraw(user, token_y, amount_y), bin_ids, active_bin_id_desired, active_bin_id_slippage, liq_0, liq_1, amount_x_desired, amount_y_desired, user_addr);
        fa_helper::safe_deposit_asset(user_addr, asset_x);
        fa_helper::safe_deposit_asset(user_addr, asset_y);
    }

    public entry fun update_liquidity(user: &signer, token: Object<AptosToken>, amount_x: u64, amount_y: u64, liq_0: vector<u64>, liq_1: vector<u64>, amount_x_desired: u64, amount_y_desired: u64) {
        let (pool_addr, _) = pool_collection::get_token_data(token);
        let pool_obj = pool::pool_object(pool_addr);
        let (token_x, token_y) = pool::pool_assets(pool_obj);
        let user_addr = address_of(user);
        let (asset_x, asset_y) = router::update_liquidity(user, token, primary_fungible_store::withdraw(user, token_x, amount_x), primary_fungible_store::withdraw(user, token_y, amount_y), liq_0, liq_1, amount_x_desired, amount_y_desired);
        fa_helper::safe_deposit_asset(user_addr, asset_x);
        fa_helper::safe_deposit_asset(user_addr, asset_y);
    } 

    public entry fun withdraw_liquidity(user: &signer, token: Object<AptosToken>, withdraw_percentage: vector<u64>, withdraw_x: bool, withdraw_y: bool, amount_x_desired: u64, amount_y_desired: u64) {
        let (asset_x, asset_y) = router::withdraw_liquidity(user, token, withdraw_percentage, withdraw_x, withdraw_y, amount_x_desired, amount_y_desired);
        fa_helper::safe_deposit_asset(address_of(user), asset_x);
        fa_helper::safe_deposit_asset(address_of(user), asset_y);
    }

    public entry fun remove_liquidity(user: &signer, token: Object<AptosToken>, amount_x_desired: u64, amount_y_desired: u64) {
        let (asset_x, asset_y) = router::remove_liquidity(user, token, amount_x_desired, amount_y_desired);
        fa_helper::safe_deposit_asset(address_of(user), asset_x);
        fa_helper::safe_deposit_asset(address_of(user), asset_y);
    }

    public entry fun claim_fees(user: &signer, token: Object<AptosToken>) {
        let (asset_x, asset_y) = router::claim_fees(user, token);
        fa_helper::safe_deposit_asset(address_of(user), asset_x);
        fa_helper::safe_deposit_asset(address_of(user), asset_y);
    }

    public entry fun claim_fees_multiple(user: &signer, tokens: vector<Object<AptosToken>>) {
        let i = 0;
        let receivers = vector::empty<address>();
        let user_addr = address_of(user);
        while(i < vector::length(&tokens)) {
            vector::push_back(&mut receivers, user_addr);
            i = i + 1;
        };
        router::claim_fees_multiple(user, tokens, receivers);
    }

    public entry fun swap_exact_x_for_y(user: &signer, pool_obj: Object<Pool>, amount_x: u64, amount_y_desired: u64) {
        let (token_x, _) = pool::pool_assets(pool_obj);
        let asset_y = router::swap_exact_x_for_y(pool_obj, primary_fungible_store::withdraw(user, token_x, amount_x), amount_y_desired);
        fa_helper::safe_deposit_asset(address_of(user), asset_y);
    }

    public entry fun swap_exact_y_for_x(user: &signer, pool_obj: Object<Pool>, amount_y: u64, amount_x_desired: u64) {
        let (_, token_y) = pool::pool_assets(pool_obj);
        let asset_x = router::swap_exact_y_for_x(pool_obj, primary_fungible_store::withdraw(user, token_y, amount_y), amount_x_desired);
        fa_helper::safe_deposit_asset(address_of(user), asset_x);
    }
}