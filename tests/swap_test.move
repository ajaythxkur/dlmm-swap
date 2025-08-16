#[test_only]
module sapi_swap::swap_test {
    use aptos_framework::timestamp;
    use aptos_framework::fungible_asset;
    use sapi_swap::pool;
    use sapi_swap::test_helper;
    use std::signer;
    use std::string;

    // #[test(owner=@owner, aptos_framework=@0x1)]
    // public fun swap(owner: &signer, aptos_framework: &signer) {
    //     timestamp::set_time_has_started_for_testing(aptos_framework);
    //     pool::initialize(owner, 10000);
    //     let base_factor = 200 / 1; // base_fee / bin_step
    //     let (mint_ref_x,_,burn_ref_x,token_x) = test_helper::create_fungible_asset(owner, b"Test0", 8);
    //     let (mint_ref_y,_,burn_ref_y,token_y) = test_helper::create_fungible_asset(aptos_framework, b"Test1", 8);
    //     let pool_obj = pool::register_pool(
    //         token_x,
    //         token_y,
    //         8388608,
    //         100,
    //         20000,
    //         1,
    //         10,
    //         4,
    //         4,
    //         4,
    //         10000
    //     );
    //     let asset_x = fungible_asset::mint(&mint_ref_x, 1000);
    //     let asset_y = fungible_asset::mint(&mint_ref_y, 1000);
    //     let (refund_x, refund_y, _) = pool::create_position(
    //         pool_obj,
    //         asset_x,
    //         asset_y,
    //         vector[8388608],
    //         vector[100],
    //         vector[100],
    //         signer::address_of(owner),
    //     );
    //     fungible_asset::burn(&burn_ref_x, refund_x);
    //     fungible_asset::burn(&burn_ref_y, refund_y);
    //     // let asset_x = fungible_asset::mint(&mint_ref_x, 10);
    //     // let asset_y = fungible_asset::mint(&mint_ref_y, 10);
    //     // let (refund_x, refund_y, _) = pool::create_position(
    //     //     pool_obj,
    //     //     asset_x,
    //     //     asset_y,
    //     //     vector[8389067, 8389068, 8389069, 8389070, 8389071, 8389072, 8389073],
    //     //     vector[0, 0, 0, 250000, 250000, 250000, 250000],
    //     //     vector[25000000, 25000000, 25000000, 25000000, 0, 0, 0],
    //     //     signer::address_of(owner),
    //     // );
    //     // fungible_asset::burn(&burn_ref_x, refund_x);
    //     // fungible_asset::burn(&burn_ref_y, refund_y);
    //     let asset_x = fungible_asset::mint(&mint_ref_x, 100);
    //     let asset_y = pool::swap_x_for_y(
    //         pool_obj,
    //         asset_x,
    //     );
    //     // std::debug::print(&fungible_asset::amount(&asset_y));
    //     fungible_asset::burn(&burn_ref_y, asset_y);
    //     // let asset_y = fungible_asset::mint(&mint_ref_y, 100000000);
    //     // let asset_x = pool::swap_y_for_x(
    //     //     pool_obj,
    //     //     asset_y,
    //     // );
    //     //  std::debug::print(&fungible_asset::amount(&asset_x));
    //     // fungible_asset::burn(&burn_ref_x, asset_x);
    // }

    #[test(owner=@owner, aptos_framework=@0x1)]
    public fun test(owner: &signer, aptos_framework: &signer) {
        timestamp::set_time_has_started_for_testing(aptos_framework);
        timestamp::fast_forward_seconds(10);
        pool::initialize(owner, 2000);
        let (mint_ref_x,_,burn_ref_x,token_x) = test_helper::create_fungible_asset(owner, b"Test0", 8);
        let (mint_ref_y,_,burn_ref_y,token_y) = test_helper::create_fungible_asset(aptos_framework, b"Test1", 8);
        // Pool registration
        let pool_obj = pool::register_pool(
            token_x,
            token_y,
            8388608,
            1000,
            1000,
            10,
            60,
            9000,
            5000,
            500,
            2000
        );
        // Position creation
        let asset_x = fungible_asset::mint(&mint_ref_x, 300000000);
        let asset_y = fungible_asset::mint(&mint_ref_y, 300000000);
        let (refund_x, refund_y, aptos_token) = pool::create_position(
            pool_obj,
            asset_x,
            asset_y,
            vector[8388606, 8388607, 8388608, 8388609, 8388610],
            vector[0, 0, 100000000, 100000000, 100000000],
            vector[100000000, 100000000, 100000000, 0, 0],
            signer::address_of(owner),
        );
        fungible_asset::burn(&burn_ref_x, refund_x);
        fungible_asset::burn(&burn_ref_y, refund_y);
        // std::debug::print(&string::utf8(b"Reserves before swap"));
        // let (size_x, size_y) = pool::pool_size(pool_obj);
        // std::debug::print(&size_x);
        // std::debug::print(&size_y);
        // Swap
        let asset_x = fungible_asset::mint(&mint_ref_x, 250000000);
        let asset_y = pool::swap_x_for_y(
            pool_obj,
            asset_x,
        );
        fungible_asset::burn(&burn_ref_y, asset_y);
        // let asset_y = fungible_asset::mint(&mint_ref_y, 5500);
        // let asset_x = pool::swap_y_for_x(
        //     pool_obj,
        //     asset_y,
        // );
        // fungible_asset::burn(&burn_ref_x, asset_x);
        // std::debug::print(&string::utf8(b"Reserves after swap"));
        // let (size_x, size_y) = pool::pool_size(pool_obj);
        // std::debug::print(&size_x);
        // std::debug::print(&size_y);
        // // close position 
        // let (asset_x, asset_y) = pool::close_position(aptos_token);
        // std::debug::print(&string::utf8(b"Position closed"));
        // std::debug::print(&fungible_asset::amount(&asset_x));
        // std::debug::print(&fungible_asset::amount(&asset_y));
        // fungible_asset::burn(&burn_ref_x, asset_x);
        // fungible_asset::burn(&burn_ref_y, asset_y);
    }
}
