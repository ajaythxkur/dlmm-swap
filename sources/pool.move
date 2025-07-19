module sapi_swap::pool {
    use std::signer;
    use std::vector;
    use std::string::{Self, String};
    use std::table::{Self, Table};
    use aptos_std::string_utils;
    use aptos_std::simple_map::{Self, SimpleMap};
    use aptos_framework::object::{Self, Object};
    use aptos_framework::fungible_asset::{Self, FungibleStore, Metadata, FungibleAsset};
    use aptos_framework::event;
    use aptos_framework::timestamp;
    use aptos_token_objects::aptos_token;
    use sapi_swap::fee_config::{Self, FeeParams};
    use sapi_swap::rewarder::{Self, RewarderManager};
    use sapi_swap::tree_math::{Self, BinsTree};
    use sapi_swap::emergency::{Self, assert_is_emergency};
    use sapi_swap::pool_collection;
    use sapi_swap::fa_helper;
    use sapi_swap::bin_math;
    use sapi_swap::fp64_math;
    friend sapi_swap::router;

    const ENOT_OWNER: u64 = 0;
    const EEXCEED_MAX_BIN_ID: u64 = 1;
    const EINVALID_BIN_STEP: u64 = 2;
    const EINVALID_INPUTS_LEN: u64 = 3;
    const EPOOL_LOCKED: u64 = 4;
    const EZERO_INPUT_AMOUNT: u64 = 5;
    const ECURRENT_LIQ_ZERO: u64 = 6;
    const EZERO_LIQUIDTY_MINTED: u64 = 7;
    const EZERO_EFFECTIVE_AMOUNT: u64 = 8;
    const EEXCEEDED_PROVIDED_AMOUNT: u64 = 9;
    const EINVALID_OUTPUT_LEN: u64 = 10;
    const ENOT_LP_OWNER: u64 = 11;
    const EINVALID_POSITION_IDX: u64 = 12;
    const EBIN_NOT_FOUND: u64 = 13;
    const EPOOL_NOT_FOUND: u64 = 14;

    // Constants
    const MAX_BIN_ID: u32 = 1 << 24;

    #[resource_group_member(group=aptos_framework::object::ObjectGroup)]
    struct Cap has key {
        extend_ref: object::ExtendRef
    }

    struct Bin has store {
        reserves_x: u64,
        reserves_y: u64,
        liquidity_gross: u128,
        fee_growth_outside_x: u128,
        fee_growth_outside_y: u128
    }

    #[resource_group_member(group=aptos_framework::object::ObjectGroup)]
    struct Pool has key {
        x_store: Object<FungibleStore>,
        y_store: Object<FungibleStore>,
        active_bin_id: u32,
        bin_step: u32,
        bins: Table<u32, Bin>,
        fee_params: FeeParams,
        fee_growth_global_x: u128,
        fee_growth_global_y: u128,
        rewarder: RewarderManager,
        collection: String,
        locked: bool,
        tree: BinsTree,
        positions: SimpleMap<u64, Position>,
        position_idx: u64,
        extend_ref: object::ExtendRef
    }

    struct Position has store {
        idx: u64,
        bin_ids: vector<u32>,
        liquidity: vector<u128>,
        fee_growth_inside_x: u128,
        fee_owed_x: u64,
        fee_growth_inside_y: u128,
        fee_owed_y: u64,
    }

    #[event]
    struct CreateFeeParamsEvent has drop, store {
        pool_addr: address,
        base_factor: u128,
        filter_period: u64,
        decay_period: u64,
        reduction_factor: u32,
        variable_fee_control: u32,
        protocol_share: u128,
        max_volatility_accum: u32,
    }

    #[event]
    struct CreatePoolEvent has drop, store {
        addr: address,
        x_addr: address,
        y_addr: address,
        active_bin_id: u32,
        bin_step: u32,
        collection_name: String,
        collection_addr: address,
        ts: u64
    }

    #[event]
    struct CreatePositionEvent has drop, store {
        addr: address,
        pool_addr: address,
        position_idx: u64,
        bin_ids: vector<u32>,
        shares: vector<u128>,
        reserves_x: u64,
        reserves_y: u64,
        lp_addr: address
    }

    #[event]
    struct UpdatePositionEvent has drop, store {
        addr: address,
        pool_addr: address,
        position_idx: u64,
        bin_ids: vector<u32>,
        old_shares: vector<u128>,
        new_shares: vector<u128>,
        reserves_x: u64,
        reserves_y: u64,
    }

    public fun initialize(account: &signer, max_protocol_fee: u128) {
        assert!(signer::address_of(account) == @owner, ENOT_OWNER);
        let constructor_ref = &object::create_named_object(account, b"app");
        let obj_signer = &object::generate_signer(constructor_ref);
        let extend_ref = object::generate_extend_ref(constructor_ref);
        fee_config::initialize(account, max_protocol_fee);
        emergency::initialize(account);
        move_to(obj_signer, Cap { extend_ref });
    }

    fun get_cap_addr(): address {
        object::create_object_address(&@owner, b"app")
    }

    inline fun get_cap_signer(): signer acquires Cap {
        object::generate_signer_for_extending(
            &borrow_global<Cap>(
                get_cap_addr()
            ).extend_ref
        )
    }

    public(friend) fun register_pool(
        token_x: Object<Metadata>, 
        token_y: Object<Metadata>, 
        active_bin_id: u32, 
        bin_step: u32, 
        base_factor: u128, 
        filter_period: u64, 
        decay_period: u64, 
        reduction_factor: u32, 
        variable_fee_control: u32, 
        max_volatility_accum: u32, 
        protocol_share: u128
    ): Object<Pool> acquires Cap {
        assert_is_emergency();
        assert!(active_bin_id <= MAX_BIN_ID, EEXCEED_MAX_BIN_ID);
        assert!(bin_step > 0 && bin_step < 10000, EINVALID_BIN_STEP); 
        let x_addr = object::object_address(&token_x);
        let y_addr = object::object_address(&token_y);
        let pool_seeds = *get_pool_seeds(x_addr, y_addr, base_factor, bin_step);
        let cap_signer = &get_cap_signer();
        let pool_constructor_ref = &object::create_named_object(cap_signer, pool_seeds);
        let pool_signer = &object::generate_signer(pool_constructor_ref);
        let pool_addr = object::address_from_constructor_ref(pool_constructor_ref);
        let fee_params = fee_config::create_fee_params(base_factor, bin_step, filter_period, decay_period, reduction_factor, variable_fee_control, max_volatility_accum, protocol_share);
        event::emit(CreateFeeParamsEvent {
            pool_addr,
            base_factor,
            filter_period,
            decay_period,
            reduction_factor,
            variable_fee_control,
            protocol_share,
            max_volatility_accum,
        });
        let collection_name = create_collection_name(token_x, token_y, base_factor, bin_step);
        let collection_addr = pool_collection::create(pool_signer, collection_name);
        let pool = Pool {
            x_store: fa_helper::create_token_store(pool_signer, token_x),
            y_store: fa_helper::create_token_store(pool_signer, token_y),
            active_bin_id,
            bin_step,
            bins: table::new(),
            fee_params,
            fee_growth_global_x: 0,
            fee_growth_global_y: 0,
            rewarder: rewarder::create_rewarder_manager(),
            collection: collection_name,
            locked: false,
            tree: tree_math::create_tree(),
            positions: simple_map::create(),
            position_idx: 0,
            extend_ref: object::generate_extend_ref(pool_constructor_ref),
        };
        move_to(pool_signer, pool);
        event::emit(CreatePoolEvent {
            addr: pool_addr,
            x_addr,
            y_addr,
            active_bin_id,
            bin_step,
            collection_name,
            collection_addr,
            ts: timestamp::now_seconds()
        });
        fa_helper::emit_token_event(token_x);
        fa_helper::emit_token_event(token_y);
        object::object_from_constructor_ref<Pool>(pool_constructor_ref)
    }

     inline fun get_pool_seeds(
        token_x: address,
        token_y: address,
        base_factor: u128,
        bin_step: u32,
    ): &vector<u8> {
        let seed = string_utils::format4(
            &b"{}-{}-{}-{}", 
            token_x,
            token_y,
            base_factor,
            bin_step,
        );
        string::bytes(&seed)
    }

    fun create_collection_name(
        token_x: Object<Metadata>,
        token_y: Object<Metadata>,
        base_factor: u128,
        bin_step: u32
    ): String {
        let token_x_symbol = fungible_asset::symbol(token_x);
        let token_y_symbol = fungible_asset::symbol(token_y);
        let name = string::utf8(b"");
        string::append(&mut name, token_x_symbol);
        string::append_utf8(&mut name, b"-");
        string::append(&mut name, token_y_symbol);
        let suffix = string_utils::format2(
            &b"-{}-{}", 
            base_factor,
            bin_step,
        );
        string::append(&mut name, suffix);
        name
    }

    public(friend) fun create_position(
        pool_obj: Object<Pool>,
        asset_x: FungibleAsset,
        asset_y: FungibleAsset,
        bin_ids: vector<u32>,
        liq_x: vector<u64>,
        liq_y: vector<u64>,
        lp_addr: address
    ): (FungibleAsset, FungibleAsset, Object<aptos_token::AptosToken>) acquires Pool { 
        assert_is_emergency();
        let bin_len = vector::length(&bin_ids);
        assert!(bin_len == vector::length(&liq_x) && bin_len == vector::length(&liq_y), EINVALID_INPUTS_LEN);
        let pool_addr = object::object_address(&pool_obj);
        let pool = borrow_global_mut<Pool>(pool_addr);
        assert_is_locked(pool.locked);
        let (refund_amount_x, refund_amount_y, liquidity) = mint_bins(pool, fungible_asset::amount(&asset_x), fungible_asset::amount(&asset_y), bin_ids, liq_x, liq_y);
        assert!(bin_len == vector::length(&liquidity), EINVALID_OUTPUT_LEN);
        pool.position_idx = pool.position_idx + 1;
        simple_map::add(&mut pool.positions, pool.position_idx, Position {
            idx: pool.position_idx,
            bin_ids,
            liquidity,
            fee_growth_inside_x: 0,
            fee_owed_x: 0,
            fee_growth_inside_y: 0,
            fee_owed_y: 0,
        });
        let pool_signer = &object::generate_signer_for_extending(&pool.extend_ref);
        let aptos_token = pool_collection::mint(pool_signer, pool.collection, pool.position_idx, pool_addr);
        object::transfer(pool_signer, aptos_token, lp_addr);
        let refund_asset_x = fungible_asset::extract(&mut asset_x, refund_amount_x);
        let refund_asset_y = fungible_asset::extract(&mut asset_y, refund_amount_y);
        fungible_asset::deposit(pool.x_store, asset_x);
        fungible_asset::deposit(pool.y_store, asset_y);
        event::emit(CreatePositionEvent {
            addr: object::object_address(&aptos_token),
            pool_addr,
            position_idx: pool.position_idx,
            bin_ids,
            shares: liquidity,
            reserves_x: fa_helper::store_balance(pool.x_store),
            reserves_y: fa_helper::store_balance(pool.y_store),
            lp_addr
        });
        (refund_asset_x, refund_asset_y, aptos_token)
    }

    fun mint_bins(pool: &mut Pool, amount_x: u64, amount_y: u64, bin_ids: vector<u32>, liq_x: vector<u64>, liq_y: vector<u64>): (u64, u64, vector<u128>) {
        let x_unspent = amount_x;
        let y_unspent = amount_y;
        let x_used = 0;
        let y_used = 0;
        let shares = vector::empty<u128>();
        let i = 0;
        while(i < vector::length(&bin_ids)) {
            let bin_id = *vector::borrow(&bin_ids, i);
            assert!(bin_id <= MAX_BIN_ID, EEXCEED_MAX_BIN_ID);
            if(!table::contains(&pool.bins, bin_id)) {
                table::add(&mut pool.bins, bin_id, Bin {
                    reserves_x: 0,
                    reserves_y: 0,
                    liquidity_gross: 0,
                    fee_growth_outside_x: 0,
                    fee_growth_outside_y: 0
                });
                tree_math::add_to_tree(&mut pool.tree, bin_id);
            };
            let bin = table::borrow_mut(&mut pool.bins, bin_id);
            let (liquidity, in_amount_x, in_amount_y) = update_bin(bin, bin_id, pool.active_bin_id, pool.bin_step, *vector::borrow(&liq_x, i), *vector::borrow(&liq_y, i));
            vector::push_back(&mut shares, liquidity);
            x_unspent = x_unspent - in_amount_x;
            y_unspent = y_unspent - in_amount_y;
            x_used = x_used + in_amount_x;
            y_used = y_used + in_amount_y;
            i = i + 1;
        };
        assert!(x_unspent + x_used <= amount_x && y_unspent + y_used <= amount_y, EEXCEEDED_PROVIDED_AMOUNT);
        (x_unspent, y_unspent, shares)
    }

    fun assert_is_locked(locked: bool) {
        assert!(locked == false, EPOOL_LOCKED);
    }

    fun update_bin(bin: &mut Bin, bin_id: u32, active_bin_id: u32, bin_step: u32, amount_x: u64, amount_y: u64): (u128, u64, u64) {
        let price = bin_math::get_price_from_bin_id_fp64(active_bin_id, bin_step);
        let (liquidity, eff_in_x, eff_in_y) = calculate_shares_and_effective_amounts_in(bin.reserves_x, bin.reserves_y, amount_x, amount_y, price, bin.liquidity_gross);
        if(bin_id != active_bin_id) {
            bin_math::assert_correct_liq_direction(eff_in_x, eff_in_y, active_bin_id, bin_id);
        };
        assert!(liquidity != 0, EZERO_LIQUIDTY_MINTED);
        assert!(eff_in_x != 0 || eff_in_y != 0, EZERO_EFFECTIVE_AMOUNT);
        bin.reserves_x = bin.reserves_x + eff_in_x;
        bin.reserves_y = bin.reserves_y + eff_in_y;
        bin.liquidity_gross = bin.liquidity_gross + liquidity;
        (liquidity, eff_in_x, eff_in_y)
    }

    fun calculate_shares_and_effective_amounts_in(reserves_x: u64, reserves_y: u64, amount_x: u64, amount_y: u64, price: u128, net_shares: u128): (u128, u64, u64) {
        assert!(amount_x != 0 || amount_y != 0, EZERO_INPUT_AMOUNT);
        let shares = bin_math::get_liquidity_fp64(amount_x, amount_y, price);
        let current_shares = bin_math::get_liquidity_fp64(reserves_x, reserves_y, price);
        if(net_shares == 0 || current_shares == 0 || shares == 0) {
            return ((shares >> 64), amount_x, amount_y)
        };
        assert!(current_shares != 0, ECURRENT_LIQ_ZERO);
        let lp_shares = ((((shares as u256) * (net_shares as u256)) / (current_shares as u256)) as u128);
        let (x_in, y_in) = bin_math::compute_effective_amounts_in(
            lp_shares,
            fp64_math::mul_div_round_up(
                lp_shares,
                current_shares,
                net_shares
            ),
            amount_x,
            amount_y,
            price
        );
        (lp_shares, x_in, y_in)
    }

    public fun update_position(
        pos_token: Object<aptos_token::AptosToken>,
        asset_x: FungibleAsset,
        asset_y: FungibleAsset,
        liq_x: vector<u64>,
        liq_y: vector<u64>,
    ): (FungibleAsset, FungibleAsset) acquires Pool {
        let (pool_addr, position_idx) = pool_collection::get_token_data(pos_token);
        let pool = borrow_global_mut<Pool>(pool_addr);
        assert_is_locked(pool.locked);

        // Borrow the position mutably
        let position = simple_map::borrow_mut(&mut pool.positions, &position_idx);

        // Validate position index
        assert!(position.idx == position_idx, EINVALID_POSITION_IDX);

        // Validate bin lengths
        let bin_len = vector::length(&position.bin_ids);
        assert!(bin_len == vector::length(&liq_x) && bin_len == vector::length(&liq_y), EINVALID_INPUTS_LEN);

        // Validate input amounts
        let amount_x = fungible_asset::amount(&asset_x);
        let amount_y = fungible_asset::amount(&asset_y);
        assert!(amount_x != 0 || amount_y != 0, EZERO_INPUT_AMOUNT);

        // Store old liquidity shares
        let old_shares = position.liquidity;

        // Extract necessary data from position before calling modify_bins
        let bin_ids = position.bin_ids;
        let liquidity = position.liquidity;

        // Drop the mutable reference to pool.positions by completing all operations on `position`
        position.liquidity = liquidity;

        // Modify bins and update liquidity
        let (refund_amount_x, refund_amount_y, new_liquidity) = modify_bins(
            pool,
            amount_x,
            amount_y,
            &bin_ids,
            &liquidity,
            liq_x,
            liq_y
        );

        // Re-borrow the position mutably to update its liquidity
        let position = simple_map::borrow_mut(&mut pool.positions, &position_idx);
        position.liquidity = new_liquidity;

        // Extract refund assets
        let refund_asset_x = fungible_asset::extract(&mut asset_x, refund_amount_x);
        let refund_asset_y = fungible_asset::extract(&mut asset_y, refund_amount_y);

        // Deposit remaining assets into the pool
        fungible_asset::deposit(pool.x_store, asset_x);
        fungible_asset::deposit(pool.y_store, asset_y);

        // Emit event
        event::emit(UpdatePositionEvent {
            addr: object::object_address(&pos_token),
            pool_addr,
            position_idx: position.idx,
            bin_ids: position.bin_ids,
            old_shares,
            new_shares: position.liquidity,
            reserves_x: fa_helper::store_balance(pool.x_store),
            reserves_y: fa_helper::store_balance(pool.y_store),
        });

        (refund_asset_x, refund_asset_y)
    }

    fun modify_bins(pool: &mut Pool, amount_x: u64, amount_y: u64, bin_ids: &vector<u32>, shares: &vector<u128>, liq_x: vector<u64>, liq_y: vector<u64>): (u64, u64, vector<u128>) {
        let x_unspent = amount_x;
        let y_unspent = amount_y;
        let x_used = 0;
        let y_used = 0;
        let shares_copy = vector::empty<u128>();
        let i = 0;
        while(i < vector::length(bin_ids)) {
            let bin_id = *vector::borrow(bin_ids, i);
            assert!(bin_id <= MAX_BIN_ID, EEXCEED_MAX_BIN_ID);
            assert!(table::contains(&pool.bins, bin_id), EBIN_NOT_FOUND);
            let bin = table::borrow_mut(&mut pool.bins, bin_id);
            let x_in = *vector::borrow(&liq_x, i); 
            let y_in = *vector::borrow(&liq_y, i);
            let share = *vector::borrow(shares, i);
            if(x_in == 0 && y_in == 0) {
                vector::push_back(&mut shares_copy, share);
                i = i + 1;
                continue;
            };
            let (liquidity, in_amount_x, in_amount_y) = update_bin(bin, bin_id, pool.active_bin_id, pool.bin_step, x_in, y_in);
            share = share + liquidity;
            vector::push_back(&mut shares_copy, share);
            x_unspent = x_unspent - in_amount_x;
            y_unspent = y_unspent - in_amount_y;
            x_used = x_used + in_amount_x;
            y_used = y_used + in_amount_y;
            i = i + 1;
        };
        assert!(x_unspent + x_used <= amount_x && y_unspent + y_used <= amount_y, EEXCEEDED_PROVIDED_AMOUNT);
        (x_unspent, y_unspent, shares_copy)
    }

    // =================== View Functions ===================
    #[view]
    public fun active_bin_id(pool_obj: Object<Pool>): u32 acquires Pool {
        let pool = borrow_global<Pool>(
            object::object_address(&pool_obj)
        );
        pool.active_bin_id
    }

    #[view]
    public fun pool_assets(pool_obj: Object<Pool>): (Object<Metadata>, Object<Metadata>) acquires Pool {
        let pool = borrow_global<Pool>(
            object::object_address(&pool_obj)
        );
        (fungible_asset::store_metadata(pool.x_store),fungible_asset::store_metadata(pool.y_store))
    }

    #[view]
    public fun pool_object(pool_addr: address): Object<Pool> {
        assert!(exists<Pool>(pool_addr), EPOOL_NOT_FOUND);
        object::address_to_object<Pool>(pool_addr)
    }

    #[view]
    public fun bin_reserves(pool_obj: Object<Pool>, bin_ids: vector<u32>): (vector<u64>, vector<u64>) acquires Pool {
        let reserves_x = vector::empty<u64>();
        let reserves_y = vector::empty<u64>();
        let pool = borrow_global<Pool>(
            object::object_address(&pool_obj)
        );
        vector::for_each(bin_ids, |bin_id| {
            let (size_x, size_y) =   if(table::contains(&pool.bins, bin_id)) {
                let bin = table::borrow(&pool.bins, bin_id);
                (bin.reserves_x, bin.reserves_y)
            } else {
                (0, 0)
            };
            vector::push_back(&mut reserves_x, size_x);
            vector::push_back(&mut reserves_y, size_y);
        });
        (reserves_x, reserves_y)
    }

    #[test_only]
    friend sapi_swap::pool_tests;
}