#[test_only]
module sapi_swap::swap_test {
    use aptos_framework::timestamp;
    use aptos_framework::fungible_asset;
    use sapi_swap::pool;
    use sapi_swap::test_helper;
    use std::signer;

    #[test(owner=@owner, aptos_framework=@0x1)]
    public fun swap(owner: &signer, aptos_framework: &signer) {
        timestamp::set_time_has_started_for_testing(aptos_framework);
        pool::initialize(owner, 10000);
        let base_factor = 1000 / 100; // base_fee / bin_step
        let (mint_ref_x,_,burn_ref_x,token_x) = test_helper::create_fungible_asset(owner, b"Test0", 6);
        let (mint_ref_y,_,burn_ref_y,token_y) = test_helper::create_fungible_asset(aptos_framework, b"Test1", 8);
        let pool_obj = pool::register_pool(
            token_x,
            token_y,
            8389070,
            100,
            25,
            3,
            10,
            4,
            4,
            4,
            10000
        );
        let asset_x = fungible_asset::mint(&mint_ref_x, 1);
        let asset_y = fungible_asset::mint(&mint_ref_y, 100);
        let (refund_x, refund_y, _) = pool::create_position(
            pool_obj,
            asset_x,
            asset_y,
            vector[8389070],
            vector[1],
            vector[100],
            signer::address_of(owner),
        );
        fungible_asset::burn(&burn_ref_x, refund_x);
        fungible_asset::burn(&burn_ref_y, refund_y);
        let asset_x = fungible_asset::mint(&mint_ref_x, 1000000);
        let asset_y = fungible_asset::mint(&mint_ref_y, 100000000);
        let (refund_x, refund_y, _) = pool::create_position(
            pool_obj,
            asset_x,
            asset_y,
            vector[8389067, 8389068, 8389069, 8389070, 8389071, 8389072, 8389073],
            vector[0, 0, 0, 250000, 250000, 250000, 250000],
            vector[25000000, 25000000, 25000000, 25000000, 0, 0, 0],
            signer::address_of(owner),
        );
        fungible_asset::burn(&burn_ref_x, refund_x);
        fungible_asset::burn(&burn_ref_y, refund_y);
        let asset_x = fungible_asset::mint(&mint_ref_x, 1000000);
        let asset_y = pool::swap_x_for_y(
            pool_obj,
            asset_x,
        );
        std::debug::print(&fungible_asset::amount(&asset_y));
        fungible_asset::burn(&burn_ref_y, asset_y);
        // let asset_y = fungible_asset::mint(&mint_ref_y, 100000000);
        // let asset_x = pool::swap_y_for_x(
        //     pool_obj,
        //     asset_y,
        // );
        //  std::debug::print(&fungible_asset::amount(&asset_x));
        // fungible_asset::burn(&burn_ref_x, asset_x);
    }
}
