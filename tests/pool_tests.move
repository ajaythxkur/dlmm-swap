// #[test_only]
// module sapi_swap::pool_tests {
//     use std::signer;
//     use aptos_framework::timestamp;
//     use aptos_framework::object::{Self, Object};
//     use aptos_framework::fungible_asset::{Self, Metadata};
//     use sapi_swap::pool::{Self, Pool};
//     use sapi_swap::test_helper;

//     public fun initialize_for_testing(account: &signer) {
//         pool::initialize(account, 10000);
//     }

//     #[test(owner=@owner, aptos_framework=@0x1)]
//     public fun test_initialize(owner: &signer, aptos_framework: &signer) {
//         timestamp::set_time_has_started_for_testing(aptos_framework);
//         initialize_for_testing(owner);
//     }

//     public fun register_test_pool(token_x: Object<Metadata>, token_y: Object<Metadata>): Object<Pool> {
//         let base_factor = 1000 / 100; // base_fee / bin_step
//         pool::register_pool(
//             token_x,
//             token_y,
//             8388608,
//             150,
//             base_factor,
//             3,
//             10,
//             4,
//             4,
//             4,
//             10000
//         )
//     }

//     #[test(owner=@owner, aptos_framework=@0x1)]
//     public fun test_register_pool(owner: &signer, aptos_framework: &signer) {
//         test_initialize(owner, aptos_framework);
//         let (_,_,_,token_x) = test_helper::create_fungible_asset(owner, b"Test0");
//         let (_,_,_,token_y) = test_helper::create_fungible_asset(aptos_framework, b"Test1");
//         register_test_pool(token_x, token_y);
//     }

//     #[test(owner=@owner, aptos_framework=@0x1)]
//     public fun test_create_position(owner: &signer, aptos_framework: &signer) {
//         test_initialize(owner, aptos_framework);
//         let (mint_ref_x,_,burn_ref_x,token_x) = test_helper::create_fungible_asset(owner, b"Test0");
//         let (mint_ref_y,_,burn_ref_y,token_y) = test_helper::create_fungible_asset(aptos_framework, b"Test1");
//         let pool_obj = register_test_pool(token_x, token_y);
//         let asset_x = fungible_asset::mint(&mint_ref_x, 10000);
//         let asset_y = fungible_asset::mint(&mint_ref_y, 10000);
//         let lp_addr = signer::address_of(owner);
//         let (refund_x, refund_y, aptos_token) = pool::create_position(
//             pool_obj,
//             asset_x,
//             asset_y,
//             vector[8388608 - 1, 8388608, 8388608 + 1],
//             vector[0, 5000, 5000],
//             vector[5000, 5000, 0],
//             lp_addr
//         );
//         assert!(object::is_owner(aptos_token, lp_addr), 0);
//         fungible_asset::burn(&burn_ref_x, refund_x);
//         fungible_asset::burn(&burn_ref_y, refund_y);
//     }

//     #[test(owner=@owner, aptos_framework=@0x1)]
//     public fun test_update_position(owner: &signer, aptos_framework: &signer) {
//         test_initialize(owner, aptos_framework);
//         let (mint_ref_x,_,burn_ref_x,token_x) = test_helper::create_fungible_asset(owner, b"Test0");
//         let (mint_ref_y,_,burn_ref_y,token_y) = test_helper::create_fungible_asset(aptos_framework, b"Test1");
//         let pool_obj = register_test_pool(token_x, token_y);
//         let asset_x = fungible_asset::mint(&mint_ref_x, 20000);
//         let asset_y = fungible_asset::mint(&mint_ref_y, 20000);
//         let lp_addr = signer::address_of(owner);
//         let (refund_x, refund_y, aptos_token) = pool::create_position(
//             pool_obj,
//             asset_x,
//             asset_y,
//             vector[8388608 - 1, 8388608, 8388608 + 1],
//             vector[0, 5000, 5000],
//             vector[5000, 5000, 0],
//             lp_addr
//         );
//         assert!(object::is_owner(aptos_token, lp_addr), 0);
//         let (refund_x, refund_y) = pool::update_position(
//             aptos_token,
//             refund_x,
//             refund_y,
//             vector[0, 5000, 5000],
//             vector[5000, 5000, 0],
//         );
//         fungible_asset::burn(&burn_ref_x, refund_x);
//         fungible_asset::burn(&burn_ref_y, refund_y);
//     }


// }